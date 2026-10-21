import { SocialLogin } from '@capgo/capacitor-social-login';
import { secureStore } from '../security/secureStore';

const KEY_CLIENT_ID = 'google_web_client_id';
const KEY_SESSION = 'google_session';

const DEFAULT_GOOGLE_CLIENT_ID =
  '265235489505-un59oh06t7ltgpk91fp47r2m6gteeosn.apps.googleusercontent.com';

const DRIVE_SCOPE = 'https://www.googleapis.com/auth/drive.appdata';
const LOGIN_SCOPES = ['openid', 'email', 'profile', DRIVE_SCOPE];
const TOKEN_REFRESH_WINDOW_MS = 5 * 60 * 1000;

export const GOOGLE_SESSION_EVENT = 'acisku:google-session-changed';

export interface GoogleSession {
  email: string;
  name: string;
  picture: string;
  accessToken: string;
  expiresAt: number;
}

let initializedClientId: string | null = null;

export async function loadGoogleClientId(): Promise<string> {
  const stored = (await secureStore.getRaw(KEY_CLIENT_ID))?.trim();
  return stored || DEFAULT_GOOGLE_CLIENT_ID;
}

export async function saveGoogleClientId(clientId: string): Promise<void> {
  const normalized = clientId
    .trim()
    .replace(/^https?:\/\//i, '')
    .replace(/\/+$/, '');
  if (!normalized) throw new Error('Web Client ID tidak boleh kosong.');
  if (!normalized.endsWith('.apps.googleusercontent.com')) {
    throw new Error('Web Client ID harus berakhiran .apps.googleusercontent.com.');
  }
  await secureStore.setRaw(KEY_CLIENT_ID, normalized);
  initializedClientId = null;
}

function notifySessionChanged(): void {
  window.dispatchEvent(new Event(GOOGLE_SESSION_EVENT));
}

export async function loadGoogleSession(): Promise<GoogleSession | null> {
  const raw = await secureStore.getRaw(KEY_SESSION);
  if (!raw) return null;

  try {
    const parsed = JSON.parse(raw) as Partial<GoogleSession>;
    if (!parsed.email || !parsed.accessToken) return null;
    return {
      email: parsed.email,
      name: parsed.name ?? parsed.email,
      picture: parsed.picture ?? '',
      accessToken: parsed.accessToken,
      expiresAt: typeof parsed.expiresAt === 'number' ? parsed.expiresAt : 0
    };
  } catch {
    return null;
  }
}

async function initialize(clientId: string): Promise<void> {
  if (initializedClientId === clientId) return;
  await SocialLogin.initialize({
    google: {
      webClientId: clientId,
      mode: 'online'
    }
  });
  initializedClientId = clientId;
}

function parseExpiry(expires: string | undefined): number {
  if (!expires) return Date.now() + 50 * 60 * 1000;
  const value = Date.parse(expires);
  return Number.isNaN(value) ? Date.now() + 50 * 60 * 1000 : value;
}

export async function signInWithGoogle(
  options: { silent?: boolean } = {}
): Promise<GoogleSession> {
  const clientId = await loadGoogleClientId();
  if (!clientId) {
    throw new Error('Isi Web Client ID Google terlebih dahulu.');
  }

  await initialize(clientId);
  const result = await SocialLogin.login({
    provider: 'google',
    options: {
      scopes: LOGIN_SCOPES,
      forceRefreshToken: true,
      style: options.silent ? 'bottom' : 'standard',
      autoSelectEnabled: options.silent === true
    }
  });

  if (result.provider !== 'google' || result.result.responseType !== 'online') {
    throw new Error('Login Google tidak mengembalikan sesi online.');
  }

  const { accessToken, profile } = result.result;
  if (!accessToken?.token) {
    throw new Error(
      'Google tidak memberikan akses Drive. Pastikan scope Drive appdata sudah disetujui saat login.'
    );
  }

  const session: GoogleSession = {
    email: profile.email ?? '',
    name: profile.name ?? profile.email ?? 'Pengguna Google',
    picture: profile.imageUrl ?? '',
    accessToken: accessToken.token,
    expiresAt: parseExpiry(accessToken.expires)
  };

  await secureStore.setRaw(KEY_SESSION, JSON.stringify(session));
  notifySessionChanged();
  return session;
}

export async function refreshGoogleSession(): Promise<GoogleSession> {
  const session = await loadGoogleSession();
  if (!session) return signInWithGoogle();

  try {
    return await signInWithGoogle({ silent: true });
  } catch {
    return signInWithGoogle();
  }
}

export async function ensureGoogleAccessToken(): Promise<string> {
  const session = await loadGoogleSession();
  if (!session) {
    return (await signInWithGoogle()).accessToken;
  }
  if (session.expiresAt - TOKEN_REFRESH_WINDOW_MS > Date.now()) {
    return session.accessToken;
  }

  try {
    return (await signInWithGoogle({ silent: true })).accessToken;
  } catch {
    return (await signInWithGoogle()).accessToken;
  }
}

export async function signOutGoogle(): Promise<void> {
  try {
    await SocialLogin.logout({ provider: 'google' });
  } catch {
    // The local session still has to be cleared when the native session is already gone.
  }
  await secureStore.remove(KEY_SESSION);
  notifySessionChanged();
}
