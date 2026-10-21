import { Capacitor } from '@capacitor/core';
import {
  AccessControl,
  BiometryType,
  NativeBiometric
} from '@capgo/capacitor-native-biometric';
import { constantTimeEqual, deriveKey, randomBytesBase64 } from './crypto';
import { secureStore } from './secureStore';

export const PIN_LENGTH = 6;

const PIN_ITERATIONS = 210_000;
const TOKEN_ITERATIONS = 120_000;
const MAX_FAILURES_BEFORE_LOCK = 5;

const KEY_PIN_VERIFIER = 'pin_verifier';
const KEY_PIN_ATTEMPTS = 'pin_attempts';
const KEY_BIOMETRIC_HASH = 'biometric_token_hash';
const KEY_BIOMETRIC_TOKEN = 'biometric_token';

interface PinVerifier {
  version: 1;
  algorithm: 'PBKDF2-SHA256';
  iterations: number;
  salt: string;
  hash: string;
}

interface AttemptState {
  failures: number;
  lockedUntil: number;
}

interface BiometricTokenRecord {
  version: 1;
  iterations: number;
  salt: string;
  hash: string;
}

export type PinResult =
  | { ok: true }
  | { ok: false; reason: 'invalid' | 'locked' | 'unavailable'; retryAfterMs?: number };

export interface BiometricAvailability {
  available: boolean;
  label: string | null;
}

export function isValidPinFormat(pin: string): boolean {
  return new RegExp(`^\\d{${PIN_LENGTH}}$`).test(pin);
}

function lockoutFor(failures: number): number {
  const tier = Math.floor(failures / MAX_FAILURES_BEFORE_LOCK);
  if (tier <= 0) return 0;
  const seconds = Math.min(30 * 2 ** (tier - 1), 1800);
  return seconds * 1000;
}

async function readAttempts(): Promise<AttemptState> {
  const stored = await secureStore.getJson<AttemptState>(KEY_PIN_ATTEMPTS);
  if (!stored || typeof stored.failures !== 'number') {
    return { failures: 0, lockedUntil: 0 };
  }
  return {
    failures: stored.failures,
    lockedUntil: typeof stored.lockedUntil === 'number' ? stored.lockedUntil : 0
  };
}

async function writeAttempts(state: AttemptState): Promise<void> {
  await secureStore.setJson(KEY_PIN_ATTEMPTS, state);
}

async function readVerifier(): Promise<PinVerifier | null> {
  const verifier = await secureStore.getJson<PinVerifier>(KEY_PIN_VERIFIER);
  if (!verifier || verifier.version !== 1 || !verifier.salt || !verifier.hash) return null;
  if (typeof verifier.iterations !== 'number' || verifier.iterations < 100_000) return null;
  return verifier;
}

export async function isPinConfigured(): Promise<boolean> {
  return (await readVerifier()) !== null;
}

export async function createPin(pin: string): Promise<void> {
  if (!isValidPinFormat(pin)) {
    throw new Error(`PIN harus ${PIN_LENGTH} digit angka.`);
  }
  const salt = randomBytesBase64(16);
  const hash = await deriveKey(pin, salt, PIN_ITERATIONS);
  const verifier: PinVerifier = {
    version: 1,
    algorithm: 'PBKDF2-SHA256',
    iterations: PIN_ITERATIONS,
    salt,
    hash
  };
  await secureStore.setJson(KEY_PIN_VERIFIER, verifier);
  await writeAttempts({ failures: 0, lockedUntil: 0 });
}

export async function verifyPin(pin: string): Promise<PinResult> {
  const verifier = await readVerifier();
  if (!verifier) return { ok: false, reason: 'unavailable' };

  const attempts = await readAttempts();
  const now = Date.now();
  if (attempts.lockedUntil > now) {
    return { ok: false, reason: 'locked', retryAfterMs: attempts.lockedUntil - now };
  }

  const candidate = await deriveKey(pin, verifier.salt, verifier.iterations);
  if (constantTimeEqual(candidate, verifier.hash)) {
    await writeAttempts({ failures: 0, lockedUntil: 0 });
    return { ok: true };
  }

  const failures = attempts.failures + 1;
  const lockoutMs = lockoutFor(failures);
  await writeAttempts({
    failures,
    lockedUntil: lockoutMs > 0 ? now + lockoutMs : 0
  });

  return lockoutMs > 0
    ? { ok: false, reason: 'locked', retryAfterMs: lockoutMs }
    : { ok: false, reason: 'invalid' };
}

export async function removePin(): Promise<void> {
  await secureStore.remove(KEY_PIN_VERIFIER);
  await secureStore.remove(KEY_PIN_ATTEMPTS);
  await disableBiometricUnlock();
}

function biometryLabel(type: BiometryType): string {
  switch (type) {
    case BiometryType.FINGERPRINT:
      return 'Sidik jari';
    case BiometryType.FACE_ID:
    case BiometryType.FACE_AUTHENTICATION:
      return 'Wajah';
    case BiometryType.IRIS_AUTHENTICATION:
      return 'Mata (iris)';
    case BiometryType.MULTIPLE:
      return 'Biometrik perangkat';
    default:
      return 'Biometrik perangkat';
  }
}

export async function getBiometricAvailability(): Promise<BiometricAvailability> {
  if (!Capacitor.isNativePlatform()) {
    return { available: false, label: null };
  }
  try {
    const result = await NativeBiometric.isAvailable({ useFallback: false });
    const available = result.isAvailable && result.deviceIsSecure;
    return { available, label: available ? biometryLabel(result.biometryType) : null };
  } catch {
    return { available: false, label: null };
  }
}

/**
 * Generates a random token, stores it in Keystore behind BiometricPrompt, and keeps
 * only a KDF hash in ordinary secure storage. Unlocking requires the OS to release
 * the token, so a boolean flag alone can never bypass authentication.
 */
export async function enableBiometricUnlock(): Promise<void> {
  const availability = await getBiometricAvailability();
  if (!availability.available) {
    throw new Error('Biometrik tidak tersedia atau perangkat belum diamankan.');
  }

  const token = randomBytesBase64(32);
  const salt = randomBytesBase64(16);
  const hash = await deriveKey(token, salt, TOKEN_ITERATIONS);
  const record: BiometricTokenRecord = {
    version: 1,
    iterations: TOKEN_ITERATIONS,
    salt,
    hash
  };

  await NativeBiometric.setData({
    key: KEY_BIOMETRIC_TOKEN,
    value: token,
    accessControl: AccessControl.BIOMETRY_ANY,
    title: 'Aktifkan Sidik Jari',
    negativeButtonText: 'Batal',
    maxAttempts: 3
  });
  await secureStore.setJson(KEY_BIOMETRIC_HASH, record);
}

export async function disableBiometricUnlock(): Promise<void> {
  if (Capacitor.isNativePlatform()) {
    await NativeBiometric.deleteData({ key: KEY_BIOMETRIC_TOKEN }).catch(() => undefined);
  }
  await secureStore.remove(KEY_BIOMETRIC_HASH);
}

export async function verifyBiometricUnlock(): Promise<boolean> {
  if (!Capacitor.isNativePlatform()) return false;
  const record = await secureStore.getJson<BiometricTokenRecord>(KEY_BIOMETRIC_HASH);
  if (!record || !record.salt || !record.hash) return false;

  try {
    const { value } = await NativeBiometric.getSecureData({
      key: KEY_BIOMETRIC_TOKEN,
      title: 'Buka Acisku',
      negativeButtonText: 'Gunakan PIN',
      maxAttempts: 3
    });
    const candidate = await deriveKey(value, record.salt, record.iterations);
    return constantTimeEqual(candidate, record.hash);
  } catch {
    return false;
  }
}
