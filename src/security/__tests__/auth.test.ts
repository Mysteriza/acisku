import { beforeEach, describe, expect, it, vi } from 'vitest';

vi.mock('@capgo/capacitor-native-biometric', () => ({
  AccessControl: { BIOMETRY_ANY: 1 },
  BiometryType: {
    NONE: 0,
    TOUCH_ID: 1,
    FACE_ID: 2,
    FINGERPRINT: 3,
    FACE_AUTHENTICATION: 4,
    IRIS_AUTHENTICATION: 5,
    MULTIPLE: 6
  },
  NativeBiometric: {
    isAvailable: vi.fn(async () => ({ isAvailable: false, biometryType: 0, deviceIsSecure: false })),
    setData: vi.fn(),
    getSecureData: vi.fn(),
    deleteData: vi.fn()
  }
}));

vi.mock('@capacitor/core', () => ({
  Capacitor: { isNativePlatform: () => false }
}));

import {
  createPin,
  isPinConfigured,
  isValidPinFormat,
  removePin,
  verifyPin
} from '../auth';

describe('PIN authentication', () => {
  beforeEach(async () => {
    await removePin();
  });

  it('accepts only six digit PINs', () => {
    expect(isValidPinFormat('123456')).toBe(true);
    expect(isValidPinFormat('12345')).toBe(false);
    expect(isValidPinFormat('1234567')).toBe(false);
    expect(isValidPinFormat('12a456')).toBe(false);
  });

  it('reports no PIN before setup', async () => {
    expect(await isPinConfigured()).toBe(false);
    expect((await verifyPin('123456')).ok).toBe(false);
  });

  it('verifies the correct PIN and rejects a wrong one', async () => {
    await createPin('123456');
    expect(await isPinConfigured()).toBe(true);

    const success = await verifyPin('123456');
    expect(success.ok).toBe(true);

    const failure = await verifyPin('000000');
    expect(failure).toEqual({ ok: false, reason: 'invalid' });
  });

  it('rejects malformed PIN creation', async () => {
    await expect(createPin('12')).rejects.toThrow();
    expect(await isPinConfigured()).toBe(false);
  });

  it('locks after five consecutive failures', async () => {
    await createPin('123456');

    for (let attempt = 0; attempt < 5; attempt += 1) {
      const result = await verifyPin('999999');
      expect(result.ok).toBe(false);
    }

    const locked = await verifyPin('123456');
    expect(locked).toEqual({
      ok: false,
      reason: 'locked',
      retryAfterMs: expect.any(Number)
    });
  });

  it('clears the verifier when the PIN is removed', async () => {
    await createPin('123456');
    await removePin();
    expect(await isPinConfigured()).toBe(false);
    expect((await verifyPin('123456')).ok).toBe(false);
  });
});
