import { afterEach, describe, expect, it, vi } from 'vitest';
import { uploadBackupToDrive } from '../googleDrive';

const DRIVE_FILES = 'https://www.googleapis.com/drive/v3/files';
const DRIVE_UPLOAD = 'https://www.googleapis.com/upload/drive/v3/files';

function jsonResponse(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    status,
    headers: { 'Content-Type': 'application/json' }
  });
}

function backup(id: string, modifiedTime: string) {
  return { id, name: `acisku-backup-${id}.json`, modifiedTime, size: '1024' };
}

afterEach(() => {
  vi.unstubAllGlobals();
});

describe('uploadBackupToDrive', () => {
  it('keeps the newest three backups and deletes the rest', async () => {
    const files = [
      backup('new', '2026-10-21T10:00:00.000Z'),
      backup('b', '2026-10-21T09:00:00.000Z'),
      backup('c', '2026-10-21T08:00:00.000Z'),
      backup('d', '2026-10-21T07:00:00.000Z'),
      backup('e', '2026-10-21T06:00:00.000Z')
    ];
    const calls: string[] = [];

    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
        const url = String(input);
        const method = init?.method ?? 'GET';
        calls.push(`${method} ${url}`);

        if (url.startsWith(DRIVE_UPLOAD) && method === 'POST') {
          return jsonResponse({ id: 'new', modifiedTime: files[0].modifiedTime });
        }

        if (url.startsWith(DRIVE_FILES) && method === 'GET') {
          return jsonResponse({ files });
        }

        if (url.startsWith(DRIVE_FILES) && method === 'DELETE') {
          return new Response(null, { status: 204 });
        }

        return new Response('unexpected request', { status: 500 });
      })
    );

    const result = await uploadBackupToDrive('token', '{"version":1}');

    expect(result).toMatchObject({ id: 'new', deletedCount: 2 });
    expect(result.cleanupWarning).toBeUndefined();

    const deletes = calls.filter((call) => call.startsWith('DELETE'));
    expect(deletes).toHaveLength(2);
    expect(deletes[0]).toContain('/d');
    expect(deletes[1]).toContain('/e');

    const listCall = calls.find((call) => call.startsWith('GET'));
    expect(listCall).toContain("name+contains+%27acisku-backup%27");
    expect(listCall).toContain('orderBy=modifiedTime+desc');
  });

  it('does not delete anything when three or fewer backups exist', async () => {
    const files = [
      backup('new', '2026-10-21T10:00:00.000Z'),
      backup('b', '2026-10-21T09:00:00.000Z')
    ];
    const calls: string[] = [];

    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
        const url = String(input);
        const method = init?.method ?? 'GET';
        calls.push(`${method} ${url}`);

        if (url.startsWith(DRIVE_UPLOAD) && method === 'POST') {
          return jsonResponse({ id: 'new', modifiedTime: files[0].modifiedTime });
        }

        if (url.startsWith(DRIVE_FILES) && method === 'GET') {
          return jsonResponse({ files });
        }

        return new Response(null, { status: 204 });
      })
    );

    const result = await uploadBackupToDrive('token', '{"version":1}');

    expect(result.deletedCount).toBe(0);
    expect(result.cleanupWarning).toBeUndefined();
    expect(calls.some((call) => call.startsWith('DELETE'))).toBe(false);
  });

  it('reports a warning when deleting an old backup fails', async () => {
    const files = [
      backup('new', '2026-10-21T10:00:00.000Z'),
      backup('b', '2026-10-21T09:00:00.000Z'),
      backup('c', '2026-10-21T08:00:00.000Z'),
      backup('d', '2026-10-21T07:00:00.000Z')
    ];

    vi.stubGlobal(
      'fetch',
      vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
        const url = String(input);
        const method = init?.method ?? 'GET';

        if (url.startsWith(DRIVE_UPLOAD) && method === 'POST') {
          return jsonResponse({ id: 'new', modifiedTime: files[0].modifiedTime });
        }

        if (url.startsWith(DRIVE_FILES) && method === 'GET') {
          return jsonResponse({ files });
        }

        if (url.startsWith(DRIVE_FILES) && method === 'DELETE') {
          return jsonResponse({ error: { message: 'delete failed' } }, 500);
        }

        return new Response(null, { status: 204 });
      })
    );

    const result = await uploadBackupToDrive('token', '{"version":1}');

    expect(result.deletedCount).toBe(0);
    expect(result.cleanupWarning).toContain('1 cadangan lama gagal dihapus');
  });
});
