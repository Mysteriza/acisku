import React from 'react';
import { FinanceProvider, useFinance } from './context/FinanceContext';
import { DeviceFrame } from './components/layout/DeviceFrame';
import { BottomNav } from './components/layout/BottomNav';
import { HomeScreen } from './components/dashboard/HomeScreen';
import { AssistantScreen } from './components/assistant/AssistantScreen';
import { RecordTransactionModal } from './components/transactions/RecordTransactionModal';
import { ReportsScreen } from './components/reports/ReportsScreen';
import { SettingsScreen } from './components/settings/SettingsScreen';
import { PinLockOverlay } from './components/security/PinLockOverlay';

const AppContent: React.FC = () => {
  const { activeTab, setActiveTab, isLocked } = useFinance();

  return (
    <>
      {/* If PIN is active and locked, show security overlay */}
      {isLocked && <PinLockOverlay />}

      {/* Main App within Device Bezel or Fullscreen Frame */}
      <DeviceFrame>
        <div className="flex-1 flex flex-col overflow-hidden relative">
          {activeTab === 'beranda' && <HomeScreen />}
          {activeTab === 'asisten' && <AssistantScreen />}
          {activeTab === 'catat' && (
            <RecordTransactionModal onClose={() => setActiveTab('beranda')} />
          )}
          {activeTab === 'laporan' && <ReportsScreen />}
          {activeTab === 'pengaturan' && <SettingsScreen />}
        </div>

        {/* 5-item Bottom Navigation (hidden during active Catat Transaksi screen to give full focus to recording) */}
        {activeTab !== 'catat' && <BottomNav />}
      </DeviceFrame>
    </>
  );
};

export function App() {
  return (
    <FinanceProvider>
      <AppContent />
    </FinanceProvider>
  );
}

export default App;
