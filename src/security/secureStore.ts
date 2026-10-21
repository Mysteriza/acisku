import { Capacitor } from '@capacitor/core';
import { SecureStorage } from '@aparajita/capacitor-secure-storage';

const KEY_PREFIX = 'acisku_';
const WEB_FALLBACK_PREFIX = 'acisku_secure_web_';

let prefixReady: Promise<void> | null = null;

function ensurePrefix(): Promise<void> {
  if (!prefixReady) {
    prefixReady = SecureStorage.setKeyPrefix(KEY_PREFIX).catch(() => {
      // Prefix is set once per process; a failure here must not block reads.
    });
  }
  return prefixReady;
}

function isNative(): boolean {
  return Capacitor.isNativePlatform();
}

function webGet(key: string): string | null {
  try {
    return localStorage.getItem(WEB_FALLBACK_PREFIX + key);
  } catch {
    return null;
  }
}

function webSet(key: string, value: string): void {
  localStorage.setItem(WEB_FALLBACK_PREFIX + key, value);
}

function webRemove(key: string): void {
  localStorage.removeItem(WEB_FALLBACK_PREFIX + key);
}

/**
 * Abstraction over Android EncryptedSharedPreferences (Keystore-backed) with a
 * localStorage fallback for browsers. The fallback is not hardware protected and
 * exists only so `vite dev` keeps working; it never stores plaintext secrets,
 * only KDF verifiers and biometric token hashes.
 */
export const secureStore = {
  async getRaw(key: string): Promise<string | null> {
    if (!isNative()) return webGet(key);
    await ensurePrefix();
    const value = await SecureStorage.get(key);
    return typeof value === 'string' ? value : value === null ? null : JSON.stringify(value);
  },

  async setRaw(key: string, value: string): Promise<void> {
    if (!isNative()) {
      webSet(key, value);
      return;
    }
    await ensurePrefix();
    await SecureStorage.set(key, value);
  },

  async remove(key: string): Promise<void> {
    if (!isNative()) {
      webRemove(key);
      return;
    }
    await ensurePrefix();
    await SecureStorage.remove(key);
  },

  async getJson<T>(key: string): Promise<T | null> {
    const raw = await this.getRaw(key);
    if (!raw) return null;
    try {
      return JSON.parse(raw) as T;
    } catch {
      return null;
    }
  },

  async setJson(key: string, value: unknown): Promise<void> {
    await this.setRaw(key, JSON.stringify(value));
  }
};
