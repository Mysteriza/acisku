import { secureStore } from '../security/secureStore';

const KEY_API = 'ai_api_key';
const KEY_MODEL = 'ai_model';
const KEY_DISABLED = 'ai_default_key_disabled';

const DEFAULT_AI_KEY =
  (import.meta.env.VITE_GEMINI_API_KEY as string | undefined)?.trim() || null;

export const DEFAULT_AI_MODEL = 'gemini-3.5-flash-lite';
export const AI_MODEL_SUGGESTIONS = [
  'gemini-3.5-flash-lite',
  'gemini-3.6-flash',
  'gemini-2.5-flash-lite',
  'gemini-2.5-flash'
];

export interface AiConfig {
  apiKey: string | null;
  model: string;
  usingDefaultKey: boolean;
  hasDefaultKey: boolean;
}

export async function loadAiConfig(): Promise<AiConfig> {
  const [storedKey, storedModel, disabled] = await Promise.all([
    secureStore.getRaw(KEY_API),
    secureStore.getRaw(KEY_MODEL),
    secureStore.getRaw(KEY_DISABLED)
  ]);

  const customKey = storedKey?.trim();
  const apiKey = customKey || (disabled === '1' ? null : DEFAULT_AI_KEY);

  return {
    apiKey,
    model: storedModel?.trim() || DEFAULT_AI_MODEL,
    usingDefaultKey: !customKey && disabled !== '1' && Boolean(DEFAULT_AI_KEY),
    hasDefaultKey: Boolean(DEFAULT_AI_KEY)
  };
}

export async function saveAiConfig(apiKey: string, model: string): Promise<void> {
  const trimmedKey = apiKey.trim();
  const trimmedModel = model.trim() || DEFAULT_AI_MODEL;
  if (!trimmedKey) throw new Error('API key tidak boleh kosong.');

  await Promise.all([
    secureStore.setRaw(KEY_API, trimmedKey),
    secureStore.setRaw(KEY_MODEL, trimmedModel),
    secureStore.remove(KEY_DISABLED)
  ]);
}

export async function removeAiKey(): Promise<void> {
  await Promise.all([
    secureStore.remove(KEY_API),
    secureStore.setRaw(KEY_DISABLED, '1')
  ]);
}

export async function restoreDefaultAiKey(): Promise<void> {
  await Promise.all([
    secureStore.remove(KEY_API),
    secureStore.remove(KEY_DISABLED)
  ]);
}
