import React, { useState } from 'react';
import { ArrowLeft, Camera, Upload, Check, AlertCircle, ShoppingCart } from 'lucide-react';
import { useFinance } from '../../context/FinanceContext';
import { formatRupiah } from '../../db/storage';

interface ReceiptScannerModalProps {
  onClose: () => void;
  onSaveSuccess: () => void;
}

interface ScannedReceiptResult {
  merchant: string;
  date: string;
  total: number;
  items: Array<{ name: string; price: number }>;
}

export const ReceiptScannerModal: React.FC<ReceiptScannerModalProps> = ({ onClose, onSaveSuccess }) => {
  const { categories, accounts, addTransaction } = useFinance();

  const [imagePreview, setImagePreview] = useState<string | null>(null);
  const [isScanning, setIsScanning] = useState(false);
  const [scanResult, setScanResult] = useState<ScannedReceiptResult | null>(null);
  const [selectedAccountId, setSelectedAccountId] = useState(() => accounts[0]?.id || '');
  const [selectedCategoryId, setSelectedCategoryId] = useState(() => {
    return categories.find(c => c.id === 'cat-shopping')?.id || categories[0]?.id || '';
  });

  // Simulated OCR processing on image
  const handleProcessImage = (imageSrc: string) => {
    setImagePreview(imageSrc);
    setIsScanning(true);
    setScanResult(null);

    setTimeout(() => {
      setIsScanning(false);
      // Realistic Indonesian Supermarket / Store Receipt
      setScanResult({
        merchant: 'Indomaret / Superindo',
        date: new Date().toISOString().split('T')[0],
        total: 185000,
        items: [
          { name: 'Minyak Goreng 2L', price: 34500 },
          { name: 'Beras Premium 5kg', price: 74000 },
          { name: 'Telur Ayam 1kg', price: 29500 },
          { name: 'Susu UHT Full Cream', price: 19000 },
          { name: 'Kopi Kenangan Ready-to-drink', price: 10500 },
          { name: 'Tissue Basah & Kering', price: 17500 }
        ]
      });
    }, 1600);
  };

  const handleFileUpload = (e: React.ChangeEvent<HTMLInputElement>) => {
    const file = e.target.files?.[0];
    if (file) {
      const reader = new FileReader();
      reader.onload = () => {
        handleProcessImage(reader.result as string);
      };
      reader.readAsDataURL(file);
    }
  };

  const handleUseMockSample = () => {
    handleProcessImage('https://images.unsplash.com/photo-1554415707-9e4901f4c7d0?auto=format&fit=crop&w=600&q=80');
  };

  const handleConfirmReceipt = () => {
    if (!scanResult) return;
    const account = accounts.find(a => a.id === selectedAccountId) || accounts[0];
    const category = categories.find(c => c.id === selectedCategoryId) || categories[0];

    const noteItems = scanResult.items.map(i => `${i.name} (${formatRupiah(i.price)})`).join(', ');

    addTransaction({
      title: `Struk: ${scanResult.merchant}`,
      amount: scanResult.total,
      type: 'expense',
      categoryId: category.id,
      categoryName: category.name,
      accountId: account.id,
      accountName: account.name,
      date: scanResult.date,
      time: new Date().toLocaleTimeString('id-ID', { hour: '2-digit', minute: '2-digit' }),
      note: `Scan Struk OCR - ${noteItems}`,
      source: 'scan'
    });

    onSaveSuccess();
  };

  return (
    <div className="flex flex-col h-full bg-[#F7FBF9] text-slate-800">
      {/* Top Header */}
      <div className="px-5 py-3.5 flex items-center justify-between border-b border-slate-100 bg-white/80 backdrop-blur-md">
        <button
          onClick={onClose}
          className="p-1.5 -ml-1.5 rounded-full text-slate-600 hover:text-slate-900 hover:bg-slate-100 transition-colors"
          aria-label="Kembali"
        >
          <ArrowLeft className="w-5 h-5" />
        </button>
        <h2 className="text-base font-bold text-slate-900 tracking-tight">Scan Nota & Struk OCR</h2>
        <div className="w-8" />
      </div>

      <div className="flex-1 px-5 pt-5 pb-24 overflow-y-auto space-y-4">
        
        {/* Upload / Camera Picker Card */}
        <div className="bg-white rounded-3xl p-5 border border-slate-100 shadow-sm text-center">
          <div className="w-14 h-14 rounded-3xl bg-indigo-50 text-indigo-600 mx-auto flex items-center justify-center mb-3">
            <Camera className="w-7 h-7" />
          </div>
          <h3 className="text-sm font-bold text-slate-900">Pindai Struk Belanja</h3>
          <p className="text-xs text-slate-500 mt-1 max-w-xs mx-auto">
            Ambil foto atau unggah gambar nota. OCR akan mengekstrak merchant, item, dan total tagihan secara otomatis.
          </p>

          <div className="mt-4 flex flex-col sm:flex-row items-center justify-center gap-2">
            <label className="w-full sm:w-auto px-4 py-2.5 rounded-2xl bg-indigo-600 text-white text-xs font-bold hover:bg-indigo-700 cursor-pointer flex items-center justify-center space-x-2 shadow-md shadow-indigo-600/20">
              <Upload className="w-4 h-4" />
              <span>Unggah Foto Nota</span>
              <input type="file" accept="image/*" onChange={handleFileUpload} className="hidden" />
            </label>

            <button
              onClick={handleUseMockSample}
              className="w-full sm:w-auto px-4 py-2.5 rounded-2xl bg-slate-100 text-slate-700 text-xs font-bold hover:bg-slate-200 transition-colors"
            >
              Coba Contoh Nota
            </button>
          </div>
        </div>

        {/* Scanning progress */}
        {isScanning && (
          <div className="p-5 rounded-3xl bg-white border border-slate-100 text-center shadow-sm">
            <div className="w-8 h-8 rounded-full border-3 border-indigo-600 border-t-transparent animate-spin mx-auto mb-2" />
            <p className="text-xs font-bold text-slate-700">Mengekstrak teks nota dengan OCR...</p>
            <p className="text-[11px] text-slate-400 mt-0.5">Membaca nama merchant, tanggal & nominal</p>
          </div>
        )}

        {/* Scan Result Review */}
        {scanResult && (
          <div className="bg-white rounded-3xl p-5 border border-slate-100 shadow-md space-y-3">
            <div className="flex items-center justify-between pb-2 border-b border-slate-100">
              <div className="flex items-center space-x-2">
                <div className="w-7 h-7 rounded-full bg-emerald-100 text-emerald-600 flex items-center justify-center">
                  <Check className="w-4 h-4 stroke-[3]" />
                </div>
                <div>
                  <h4 className="text-xs font-bold text-slate-900">{scanResult.merchant}</h4>
                  <span className="text-[10px] text-slate-400">{scanResult.date}</span>
                </div>
              </div>
              <span className="text-sm font-extrabold text-emerald-600">
                {formatRupiah(scanResult.total)}
              </span>
            </div>

            {/* Itemized List */}
            <div>
              <span className="text-[10px] font-bold text-slate-400 uppercase tracking-wider block mb-1.5">
                Rincian Item Nota:
              </span>
              <div className="space-y-1.5 bg-slate-50 p-3 rounded-2xl">
                {scanResult.items.map((item, idx) => (
                  <div key={idx} className="flex items-center justify-between text-xs">
                    <span className="text-slate-700">{item.name}</span>
                    <span className="font-semibold text-slate-900">{formatRupiah(item.price)}</span>
                  </div>
                ))}
              </div>
            </div>

            {/* Account & Category options */}
            <div className="grid grid-cols-2 gap-2 pt-2">
              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Rekening Pembayaran</label>
                <select
                  value={selectedAccountId}
                  onChange={e => setSelectedAccountId(e.target.value)}
                  className="w-full bg-slate-50 border border-slate-200 rounded-xl p-2 text-xs font-semibold"
                >
                  {accounts.filter(a => !a.isArchived).map(a => (
                    <option key={a.id} value={a.id}>{a.name}</option>
                  ))}
                </select>
              </div>

              <div>
                <label className="text-[10px] font-bold text-slate-500 block mb-1">Kategori</label>
                <select
                  value={selectedCategoryId}
                  onChange={e => setSelectedCategoryId(e.target.value)}
                  className="w-full bg-slate-50 border border-slate-200 rounded-xl p-2 text-xs font-semibold"
                >
                  {categories.filter(c => c.type === 'expense').map(c => (
                    <option key={c.id} value={c.id}>{c.name}</option>
                  ))}
                </select>
              </div>
            </div>

            <button
              onClick={handleConfirmReceipt}
              className="w-full py-3 rounded-2xl bg-emerald-600 text-white text-xs font-bold hover:bg-emerald-700 shadow-md shadow-emerald-600/20 mt-2 transition-all"
            >
              Simpan Transaksi Struk Ini
            </button>
          </div>
        )}

      </div>
    </div>
  );
};
