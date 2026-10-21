const DRIVE_FILES = 'https://www.googleapis.com/drive/v3/files';
const DRIVE_UPLOAD = 'https://www.googleapis.com/upload/drive/v3/files';
const BACKUP_PREFIX = 'acisku-backup';
const MAX_DRIVE_BACKUPS = 3;
const MAX_BACKUP_BYTES = 20 * 1024 * 1024;

class DriveError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'DriveError';
  }
}

interface DriveFile {
  id: string;
  name?: string;
  modifiedTime?: string;
  size?: string;
}

async function readError(response: Response): Promise<string> {
  try {
    const payload = (await response.json()) as { error?: { message?: string } };
    return payload.error?.message ?? `HTTP ${response.status}`;
  } catch {
    return `HTTP ${response.status}`;
  }
}

async function listBackups(accessToken: string): Promise<DriveFile[]> {
  const params = new URLSearchParams({
    spaces: 'appDataFolder',
    q: `name contains '${BACKUP_PREFIX}' and trashed = false`,
    orderBy: 'modifiedTime desc',
    fields: 'files(id,name,modifiedTime,size)',
    pageSize: '100'
  });

  const response = await fetch(`${DRIVE_FILES}?${params.toString()}`, {
    headers: { Authorization: `Bearer ${accessToken}` }
  });

  if (!response.ok) {
    throw new DriveError(`Gagal membaca Drive: ${await readError(response)}`);
  }

  const payload = (await response.json()) as { files?: DriveFile[] };
  return payload.files ?? [];
}

async function deleteBackup(accessToken: string, id: string): Promise<void> {
  const response = await fetch(`${DRIVE_FILES}/${encodeURIComponent(id)}`, {
    method: 'DELETE',
    headers: { Authorization: `Bearer ${accessToken}` }
  });

  if (!response.ok) {
    throw new DriveError(`Gagal menghapus cadangan lama: ${await readError(response)}`);
  }
}

async function pruneBackups(
  accessToken: string,
  keepId: string
): Promise<{ deletedCount: number; cleanupWarning?: string }> {
  const files = await listBackups(accessToken);
  const keep = new Set([
    keepId,
    ...files
      .filter((file) => file.id !== keepId)
      .slice(0, MAX_DRIVE_BACKUPS - 1)
      .map((file) => file.id)
  ]);
  const stale = files.filter((file) => !keep.has(file.id));
  const results = await Promise.allSettled(
    stale.map((file) => deleteBackup(accessToken, file.id))
  );
  const failed = results.filter((result) => result.status === 'rejected').length;

  return {
    deletedCount: stale.length - failed,
    cleanupWarning: failed > 0 ? `${failed} cadangan lama gagal dihapus.` : undefined
  };
}

function buildBackupName(): string {
  const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
  return `${BACKUP_PREFIX}-${timestamp}.json`;
}

function backupByteLength(json: string): number {
  return new TextEncoder().encode(json).byteLength;
}

export async function uploadBackupToDrive(
  accessToken: string,
  json: string
): Promise<{ id: string; modifiedTime?: string; deletedCount: number; cleanupWarning?: string }> {
  if (backupByteLength(json) > MAX_BACKUP_BYTES) {
    throw new DriveError('Ukuran cadangan terlalu besar (maksimal 20 MB).');
  }

  const boundary = `acisku-${Date.now()}-${Math.random().toString(16).slice(2)}`;
  const metadata = JSON.stringify({
    name: buildBackupName(),
    parents: ['appDataFolder'],
    mimeType: 'application/json'
  });

  const body = [
    `--${boundary}`,
    'Content-Type: application/json; charset=UTF-8',
    '',
    metadata,
    `--${boundary}`,
    'Content-Type: application/json; charset=UTF-8',
    '',
    json,
    `--${boundary}--`,
    ''
  ].join('\r\n');

  const response = await fetch(
    `${DRIVE_UPLOAD}?uploadType=multipart&fields=id,modifiedTime`,
    {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${accessToken}`,
        'Content-Type': `multipart/related; boundary=${boundary}`
      },
      body
    }
  );

  if (!response.ok) {
    throw new DriveError(`Gagal membuat cadangan: ${await readError(response)}`);
  }

  const payload = (await response.json()) as DriveFile;

  try {
    const retention = await pruneBackups(accessToken, payload.id);
    return { id: payload.id, modifiedTime: payload.modifiedTime, ...retention };
  } catch (error) {
    return {
      id: payload.id,
      modifiedTime: payload.modifiedTime,
      deletedCount: 0,
      cleanupWarning:
        error instanceof Error ? error.message : 'Cadangan lama gagal dihapus.'
    };
  }
}

export async function downloadBackupFromDrive(
  accessToken: string
): Promise<{ json: string; modifiedTime?: string } | null> {
  const [file] = await listBackups(accessToken);
  if (!file) return null;

  const declaredSize = Number(file.size ?? '0');
  if (declaredSize > MAX_BACKUP_BYTES) {
    throw new DriveError('Ukuran cadangan di Drive terlalu besar (maksimal 20 MB).');
  }

  const response = await fetch(
    `${DRIVE_FILES}/${encodeURIComponent(file.id)}?alt=media`,
    { headers: { Authorization: `Bearer ${accessToken}` } }
  );

  if (!response.ok) {
    throw new DriveError(`Gagal mengunduh cadangan: ${await readError(response)}`);
  }

  const json = await response.text();
  if (backupByteLength(json) > MAX_BACKUP_BYTES) {
    throw new DriveError('Ukuran cadangan di Drive terlalu besar (maksimal 20 MB).');
  }

  return { json, modifiedTime: file.modifiedTime };
}
