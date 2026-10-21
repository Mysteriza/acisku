import { describe, expect, it } from 'vitest';
import {
  base64ToBytes,
  bytesToBase64,
  constantTimeEqual,
  deriveKey,
  randomBytesBase64
} from '../crypto';

describe('crypto helpers', () => {
  it('round-trips base64 without data loss', () => {
    const bytes = new Uint8Array([0, 1, 2, 127, 128, 255]);
    expect(Array.from(base64ToBytes(bytesToBase64(bytes)))).toEqual(Array.from(bytes));
  });

  it('generates distinct salts', () => {
    expect(randomBytesBase64(16)).not.toEqual(randomBytesBase64(16));
  });

  it('is deterministic for the same key and salt', async () => {
    const salt = randomBytesBase64(16);
    const first = await deriveKey('123456', salt, 150_000);
    const second = await deriveKey('123456', salt, 150_000);
    expect(first).toBe(second);
  });

  it('changes output when the salt or key changes', async () => {
    const salt = randomBytesBase64(16);
    const first = await deriveKey('123456', salt, 150_000);
    const otherSalt = await deriveKey('123456', randomBytesBase64(16), 150_000);
    const otherPin = await deriveKey('654321', salt, 150_000);

    expect(first).not.toBe(otherSalt);
    expect(first).not.toBe(otherPin);
  });

  it('compares equal and unequal strings safely', () => {
    expect(constantTimeEqual('abc', 'abc')).toBe(true);
    expect(constantTimeEqual('abc', 'abd')).toBe(false);
    expect(constantTimeEqual('abc', 'abcd')).toBe(false);
    expect(constantTimeEqual('', '')).toBe(true);
  });
});
