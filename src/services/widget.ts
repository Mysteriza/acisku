import { Capacitor, registerPlugin } from '@capacitor/core';

interface AciskuWidgetPlugin {
  updateSnapshot(options: {
    balance: string;
    income: string;
    expense: string;
    date: string;
  }): Promise<void>;
  requestPin(): Promise<{ supported: boolean }>;
}

const AciskuWidget = registerPlugin<AciskuWidgetPlugin>('AciskuWidget');

export async function updateWidgetSnapshot(options: {
  balance: string;
  income: string;
  expense: string;
  date: string;
}): Promise<void> {
  if (!Capacitor.isNativePlatform()) return;
  try {
    await AciskuWidget.updateSnapshot(options);
  } catch {
    // Widget updates must never interrupt the main app.
  }
}

export async function requestPinWidget(): Promise<boolean> {
  if (!Capacitor.isNativePlatform()) {
    throw new Error('Widget homescreen hanya tersedia di aplikasi Android.');
  }
  const result = await AciskuWidget.requestPin();
  return result.supported;
}
