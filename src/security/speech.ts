import { Capacitor } from '@capacitor/core';
import { SpeechRecognition } from '@capacitor-community/speech-recognition';

const LANGUAGE = 'id-ID';

export class SpeechUnavailableError extends Error {
  constructor(message: string) {
    super(message);
    this.name = 'SpeechUnavailableError';
  }
}

type WebSpeechRecognition = {
  lang: string;
  continuous: boolean;
  interimResults: boolean;
  onresult: ((event: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
  onerror: (() => void) | null;
  onend: (() => void) | null;
  start: () => void;
  stop: () => void;
};

function getWebSpeechConstructor(): (new () => WebSpeechRecognition) | null {
  if (typeof window === 'undefined') return null;
  const scope = window as unknown as {
    SpeechRecognition?: new () => WebSpeechRecognition;
    webkitSpeechRecognition?: new () => WebSpeechRecognition;
  };
  return scope.SpeechRecognition || scope.webkitSpeechRecognition || null;
}

async function listenWithNative(): Promise<string> {
  const permission = await SpeechRecognition.requestPermissions();
  if (permission.speechRecognition !== 'granted') {
    throw new SpeechUnavailableError('Izin mikrofon ditolak. Aktifkan izin mikrofon di pengaturan Android.');
  }

  const availability = await SpeechRecognition.available();
  if (!availability.available) {
    throw new SpeechUnavailableError('Pengenalan suara tidak tersedia di perangkat ini.');
  }

  const result = await SpeechRecognition.start({
    language: LANGUAGE,
    maxResults: 3,
    partialResults: false,
    popup: false
  });

  const transcript = result.matches?.[0]?.trim();
  if (!transcript) {
    throw new SpeechUnavailableError('Tidak ada suara yang terdeteksi. Coba lagi.');
  }
  return transcript;
}

async function listenWithWeb(): Promise<string> {
  const Constructor = getWebSpeechConstructor();
  if (!Constructor) {
    throw new SpeechUnavailableError(
      'Perangkat ini tidak mendukung pengenalan suara. Ketik kalimat transaksi secara manual.'
    );
  }

  return new Promise<string>((resolve, reject) => {
    const recognition = new Constructor();
    recognition.lang = LANGUAGE;
    recognition.continuous = false;
    recognition.interimResults = false;

    recognition.onresult = event => {
      const transcript = event.results?.[0]?.[0]?.transcript?.trim() ?? '';
      if (transcript) resolve(transcript);
      else reject(new SpeechUnavailableError('Tidak ada suara yang terdeteksi. Coba lagi.'));
    };
    recognition.onerror = () => {
      reject(new SpeechUnavailableError('Mikrofon tidak dapat diakses. Periksa izin browser.'));
    };

    try {
      recognition.start();
    } catch {
      reject(new SpeechUnavailableError('Pengenalan suara gagal dimulai.'));
    }
  });
}

export async function listenOnce(): Promise<string> {
  if (Capacitor.isNativePlatform()) {
    return listenWithNative();
  }
  return listenWithWeb();
}
