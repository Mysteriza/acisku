import React, { useEffect, useState } from 'react';
import { Capacitor } from '@capacitor/core';
import { App as CapacitorApp } from '@capacitor/app';
import { Loader2 } from 'lucide-react';
import { FinanceProvider, useFinance } from './context/FinanceContext';
import { BrandMark } from './components/common/BrandMark';
import { DeviceFrame } from './components/layout/DeviceFrame';
import { BottomNav } from './components/layout/BottomNav';
import { HomeScreen } from './components/dashboard/HomeScreen';
import { AssistantScreen } from './components/assistant/AssistantScreen';
import { RecordTransactionModal } from './components/transactions/RecordTransactionModal';
import { ReportsScreen } from './components/reports/ReportsScreen';
import { SettingsScreen } from './components/settings/SettingsScreen';
import { PinLockOverlay } from './components/security/PinLockOverlay';
import { PinSetupGate } from './components/security/PinSetupGate';
import { GoogleLoginGate } from './components/security/GoogleLoginGate';
import { GOOGLE_SESSION_EVENT, loadGoogleSession } from './services/googleAuth';
import { syncScheduledNotifications } from './services/notifications';
import { updateWidgetSnapshot } from './services/widget';
import { formatRupiah } from './db/storage';

const isNative = Capacitor.isNativePlatform();
const PIN_SETUP_FLAG = 'acisku_pin_setup_done';

const BootSplash: React.FC = () => (
  <div className="h-[100dvh] w-full bg-[#F7FBF9] flex flex-col items-center justify-center space-y-4">
    <div className="w-14 h-14 rounded-3xl bg-emerald-600 flex items-center justify-center shadow-sm">
      <BrandMark className="w-9 h-9" variant="mono" />
    </div>
    <Loader2 className="w-5 h-5 text-emerald-600 animate-spin" />
  </div>
);

const ActiveScreen: React.FC = () => {
  const { activeTab, setActiveTab } = useFinance();

  return (
    <>
      {activeTab === 'beranda' && <HomeScreen />}
      {activeTab === 'asisten' && <AssistantScreen />}
      {activeTab === 'catat' && (
        <RecordTransactionModal onClose={() => setActiveTab('beranda')} />
      )}
      {activeTab === 'laporan' && <ReportsScreen />}
      {activeTab === 'pengaturan' && <SettingsScreen />}
    </>
  );
};

const AppContent: React.FC = () => {
  const {
    activeTab,
    setActiveTab,
    isLocked,
    lockApp,
    notifications,
    totalBalance,
    todayIncome,
    todayExpense,
    settings
  } = useFinance();

  const [googleGate, setGoogleGate] = useState<'checking' | 'required' | 'ready'>(
    isNative ? 'checking' : 'ready'
  );
  const [pinSetupDone, setPinSetupDone] = useState(
    () => localStorage.getItem(PIN_SETUP_FLAG) === '1'
  );

  useEffect(() => {
    if (!isNative) return;
    let active = true;

    const checkSession = async () => {
      const session = await loadGoogleSession().catch(() => null);
      if (active) setGoogleGate(session ? 'ready' : 'required');
    };

    void checkSession();
    const onSessionChanged = () => {
      setGoogleGate('checking');
      void checkSession();
    };
    window.addEventListener(GOOGLE_SESSION_EVENT, onSessionChanged);

    return () => {
      active = false;
      window.removeEventListener(GOOGLE_SESSION_EVENT, onSessionChanged);
    };
  }, []);

  useEffect(() => {
    if (!isNative || isLocked || googleGate !== 'ready') return;
    void syncScheduledNotifications(notifications).catch(() => undefined);
  }, [notifications, isLocked, googleGate]);

  useEffect(() => {
    if (!isNative) return;
    const date = new Date().toLocaleDateString('id-ID', {
      weekday: 'short',
      day: 'numeric',
      month: 'short'
    });

    if (isLocked || googleGate !== 'ready') {
      void updateWidgetSnapshot({
        balance: 'Rp ***',
        income: 'Rp ***',
        expense: 'Rp ***',
        date
      });
      return;
    }

    const hidden = settings.isBalanceHidden;
    void updateWidgetSnapshot({
      balance: hidden ? 'Rp ***' : formatRupiah(totalBalance),
      income: hidden ? 'Rp ***' : `+${formatRupiah(todayIncome)}`,
      expense: hidden ? 'Rp ***' : `-${formatRupiah(todayExpense)}`,
      date
    });
  }, [
    totalBalance,
    todayIncome,
    todayExpense,
    settings.isBalanceHidden,
    isLocked,
    googleGate
  ]);

  useEffect(() => {
    if (!isNative || !settings.isPinActive || pinSetupDone) return;
    localStorage.setItem(PIN_SETUP_FLAG, '1');
    setPinSetupDone(true);
  }, [settings.isPinActive, pinSetupDone]);

  useEffect(() => {
    if (!isNative || !settings.isPinActive) return;

    const stateListener = CapacitorApp.addListener('appStateChange', ({ isActive }) => {
      if (!isActive) lockApp();
    });

    return () => {
      void stateListener.then(handle => handle.remove());
    };
  }, [settings.isPinActive, lockApp]);

  useEffect(() => {
    if (!isNative) return;

    const backListener = CapacitorApp.addListener('backButton', () => {
      if (activeTab !== 'beranda') {
        setActiveTab('beranda');
      } else {
        void CapacitorApp.exitApp();
      }
    });

    const urlListener = CapacitorApp.addListener('appUrlOpen', event => {
      try {
        const action = new URL(event.url).searchParams.get('action');
        if (action === 'assistant') {
          setActiveTab('asisten');
        } else if (action === 'open') {
          setActiveTab('beranda');
        } else if (action === 'income' || action === 'expense' || action === 'voice') {
          setActiveTab('catat');
        }
      } catch {
        // Ignore malformed deep links.
      }
    });

    return () => {
      void backListener.then(handle => handle.remove());
      void urlListener.then(handle => handle.remove());
    };
  }, [activeTab, setActiveTab]);

  if (isNative && googleGate === 'checking') {
    return <BootSplash />;
  }

  if (isNative && googleGate === 'required') {
    return <GoogleLoginGate onAuthenticated={() => setGoogleGate('ready')} />;
  }

  if (isNative && !settings.isPinActive && !pinSetupDone) {
    return <PinSetupGate onComplete={() => setPinSetupDone(true)} />;
  }

  return (
    <>
      {isLocked && <PinLockOverlay />}

      {isNative ? (
        <div className="h-[100dvh] w-full flex flex-col overflow-hidden bg-[#F7FBF9]">
          <main className="safe-top flex-1 min-h-0 flex flex-col overflow-hidden">
            <ActiveScreen />
          </main>
          {activeTab !== 'catat' && <BottomNav />}
        </div>
      ) : (
        <DeviceFrame>
          <div className="flex-1 min-h-0 flex flex-col overflow-hidden relative">
            <ActiveScreen />
          </div>
          {activeTab !== 'catat' && <BottomNav />}
        </DeviceFrame>
      )}
    </>
  );
};

function App() {
  return (
    <FinanceProvider>
      <AppContent />
    </FinanceProvider>
  );
}

export default App;
