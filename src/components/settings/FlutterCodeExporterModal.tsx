import React, { useState } from 'react';
import { X, Code2, Download, Copy, Check, FileText, Database, Layers } from 'lucide-react';

interface FlutterCodeExporterModalProps {
  onClose: () => void;
}

export const FlutterCodeExporterModal: React.FC<FlutterCodeExporterModalProps> = ({ onClose }) => {
  const [activeTab, setActiveTab] = useState<'drift' | 'main' | 'pubspec' | 'readme'>('drift');
  const [copied, setCopied] = useState(false);

  const driftCode = `// lib/database/app_database.dart
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

part 'app_database.g.dart';

// --- TABLE DEFINITIONS (Integer Rupiah & Strict Isolation) ---

@DataClassName('AccountEntry')
class Accounts extends Table {
  TextColumn get id => text()();
  TextColumn get name => text().withLength(min: 1, max: 50)();
  TextColumn get type => text()(); // 'bank', 'ewallet', 'cash', 'savings'
  IntColumn get balance => integer().withDefault(const Constant(0))(); // Integer Rupiah
  IntColumn get initialBalance => integer().withDefault(const Constant(0))();
  TextColumn get iconName => text().withDefault(const Constant('account'))();
  TextColumn get color => text().withDefault(const Constant('#10B981'))();
  BoolColumn get isArchived => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('CategoryEntry')
class Categories extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()(); // 'expense' or 'income'
  TextColumn get icon => text()();
  TextColumn get color => text()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('TransactionEntry')
class Transactions extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  IntColumn get amount => integer()(); // Integer Rupiah (No float rounding)
  TextColumn get type => text()(); // 'expense', 'income', 'transfer'
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get categoryName => text()();
  TextColumn get accountId => text().references(Accounts, #id)();
  TextColumn get accountName => text()();
  TextColumn get targetAccountId => text().nullable().references(Accounts, #id)();
  TextColumn get targetAccountName => text().nullable()();
  IntColumn get transferFee => integer().withDefault(const Constant(0))();
  TextColumn get date => text()(); // YYYY-MM-DD
  TextColumn get time => text()(); // HH:mm
  IntColumn get timestamp => integer()();
  TextColumn get note => text().nullable()();
  TextColumn get source => text().withDefault(const Constant('manual'))(); // 'manual', 'voice', 'scan'

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BudgetEntry')
class Budgets extends Table {
  TextColumn get id => text()();
  TextColumn get categoryId => text().references(Categories, #id)();
  TextColumn get categoryName => text()();
  IntColumn get limitAmount => integer()();
  TextColumn get period => text().withDefault(const Constant('monthly'))();
  TextColumn get month => text()(); // YYYY-MM
  RealColumn get alertThreshold => real().withDefault(const Constant(0.80))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('SavingsGoalEntry')
class SavingsGoals extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  IntColumn get targetAmount => integer()();
  IntColumn get currentAmount => integer().withDefault(const Constant(0))();
  TextColumn get targetDate => text().nullable()();
  TextColumn get icon => text().withDefault(const Constant('laptop'))();
  TextColumn get color => text().withDefault(const Constant('#10B981'))();
  TextColumn get linkedAccountId => text().nullable().references(Accounts, #id)();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Accounts, Categories, Transactions, Budgets, SavingsGoals])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      // Future schema migrations
    },
  );

  // --- ATOMIC LEDGER OPERATIONS ---
  Future<void> insertTransactionWithLedger(TransactionsCompanion tx) {
    return transaction(() async {
      await into(transactions).insert(tx);

      final amount = tx.amount.value;
      final type = tx.type.value;

      if (type == 'expense') {
        await customUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          variables: [Variable.withInt(amount), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
      } else if (type == 'income') {
        await customUpdate(
          'UPDATE accounts SET balance = balance + ? WHERE id = ?',
          variables: [Variable.withInt(amount), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
      } else if (type == 'transfer') {
        final fee = tx.transferFee.value;
        await customUpdate(
          'UPDATE accounts SET balance = balance - ? WHERE id = ?',
          variables: [Variable.withInt(amount + fee), Variable.withString(tx.accountId.value)],
          updates: {accounts},
        );
        if (tx.targetAccountId.value != null) {
          await customUpdate(
            'UPDATE accounts SET balance = balance + ? WHERE id = ?',
            variables: [Variable.withInt(amount), Variable.withString(tx.targetAccountId.value!)],
            updates: {accounts},
          );
        }
      }
    });
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'acisku_db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}`;

  const mainFlutterCode = `// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: AciskuApp()));
}

class AciskuApp extends StatelessWidget {
  const AciskuApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Acisku',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF7FBF9),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF10B981),
          primary: const Color(0xFF10B981),
          secondary: const Color(0xFF6366F1),
          surface: Colors.white,
        ),
        textTheme: GoogleFonts.plusJakartaSansTextTheme(),
      ),
      home: const MainNavigationShell(),
    );
  }
}

class MainNavigationShell extends StatefulWidget {
  const MainNavigationShell({super.key});

  @override
  State<MainNavigationShell> createState() => _MainNavigationShellState();
}

class _MainNavigationShellState extends State<MainNavigationShell> {
  int _currentIndex = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: const [
          Center(child: Text('Beranda Acisku')),
          Center(child: Text('Asisten Acisku')),
          Center(child: Text('Catat Transaksi')),
          Center(child: Text('Laporan Keuangan')),
          Center(child: Text('Pengaturan')),
        ],
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (idx) => setState(() => _currentIndex = idx),
        selectedItemColor: const Color(0xFF10B981),
        unselectedItemColor: const Color(0xFF6B7280),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Beranda'),
          BottomNavigationBarItem(icon: Icon(Icons.auto_awesome_outlined), label: 'Asisten'),
          BottomNavigationBarItem(icon: Icon(Icons.add_circle, size: 36), label: ''),
          BottomNavigationBarItem(icon: Icon(Icons.bar_chart_outlined), label: 'Laporan'),
          BottomNavigationBarItem(icon: Icon(Icons.settings_outlined), label: 'Pengaturan'),
        ],
      ),
    );
  }
}`;

  const pubspecCode = `name: acisku
description: Advanced Personal Finance & Expense Tracker for Android.
publish_to: 'none'
version: 1.0.0+1

environment:
  sdk: '>=3.2.0 <4.0.0'

dependencies:
  flutter:
    sdk: flutter
  flutter_riverpod: ^2.5.1
  drift: ^2.16.0
  drift_flutter: ^0.1.1
  sqlite3_flutter_libs: ^0.5.21
  path_provider: ^2.1.2
  path: ^1.9.0
  intl: ^0.19.0
  flutter_secure_storage: ^9.0.0
  local_auth: ^2.2.0
  google_sign_in: ^6.2.1
  flutter_local_notifications: ^17.1.0
  speech_to_text: ^6.6.1
  fl_chart: ^0.67.0
  google_fonts: ^6.2.0

dev_dependencies:
  flutter_test:
    sdk: flutter
  flutter_lints: ^3.0.0
  drift_dev: ^2.16.0
  build_runner: ^2.4.9`;

  const readmeCode = `# Acisku — Advanced Personal Finance & Expense Tracker

Aplikasi pencatatan keuangan pribadi dengan desain **Neo-Fintech Minimalism + Restrained Glassmorphism**, database lokal SQLite (Drift), Asisten AI Read-Only, dan sinkronisasi awan.

## Fitur Utama
1. **Beranda**: Total Saldo Seluruh Dompet (Emerald Glassmorphic Card), Dompet Saya, Pantauan Anggaran, Target Tabungan, Transaksi Terbaru.
2. **Catat Transaksi**: Input Manual, Voice-assisted Parsing ("Coba ucapkan..."), dan Scan Struk OCR dengan dialog konfirmasi sebelum disimpan.
3. **Asisten Acisku**: Read-Only Financial Advisory, Insight harian otomatis, komputasi agregasi keuangan deterministik.
4. **Laporan**: Filter harian/mingguan/bulanan/tahunan, grafik Tren Arus Kas SVG/fl_chart, ekspor CSV & PDF.
5. **Keamanan**: PIN 6 digit, Biometrik Sidik Jari, 2-Step Reset Transaksi dengan konfirmasi ketik 'KONFIRMASI'.

## Cara Menjalankan Project Flutter:
\`\`\`bash
# 1. Unduh dependencies
flutter pub get

# 2. Generate kode Drift SQLite
dart run build_runner build --delete-conflicting-outputs

# 3. Jalankan aplikasi pada Android emulator atau device
flutter run
\`\`\`
`;

  const getCurrentCode = () => {
    switch (activeTab) {
      case 'drift': return driftCode;
      case 'main': return mainFlutterCode;
      case 'pubspec': return pubspecCode;
      case 'readme': return readmeCode;
    }
  };

  const handleCopy = () => {
    navigator.clipboard.writeText(getCurrentCode());
    setCopied(true);
    setTimeout(() => setCopied(false), 2000);
  };

  const handleDownloadFile = () => {
    const filename = activeTab === 'drift' ? 'app_database.dart' 
      : activeTab === 'main' ? 'main.dart' 
      : activeTab === 'pubspec' ? 'pubspec.yaml' : 'README.md';
    
    const blob = new Blob([getCurrentCode()], { type: 'text/plain;charset=utf-8' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = filename;
    link.click();
    URL.revokeObjectURL(url);
  };

  return (
    <div className="fixed inset-0 bg-slate-900/60 backdrop-blur-sm z-50 flex items-center justify-center p-4">
      <div className="bg-white rounded-3xl p-5 max-w-md w-full max-h-[92vh] overflow-hidden flex flex-col shadow-2xl border border-slate-100 animate-in fade-in zoom-in-95">
        
        {/* Header */}
        <div className="flex items-center justify-between pb-3 border-b border-slate-100 flex-shrink-0">
          <div className="flex items-center space-x-2">
            <div className="w-7 h-7 rounded-xl bg-indigo-50 text-indigo-600 flex items-center justify-center">
              <Code2 className="w-4 h-4" />
            </div>
            <div>
              <h3 className="text-sm font-bold text-slate-900">Flutter & SQLite Architecture</h3>
              <span className="text-[10px] text-slate-400">Drift Tables, Migrations & Project Files</span>
            </div>
          </div>
          <button onClick={onClose} className="p-1 text-slate-400 hover:text-slate-600">
            <X className="w-4 h-4" />
          </button>
        </div>

        {/* Tab Switcher */}
        <div className="flex items-center p-1 bg-slate-100 rounded-xl mt-3 flex-shrink-0">
          <button
            onClick={() => setActiveTab('drift')}
            className={`flex-1 py-1 text-xs font-bold rounded-lg transition-colors ${
              activeTab === 'drift' ? 'bg-white text-indigo-600 shadow-2xs' : 'text-slate-600'
            }`}
          >
            Drift SQLite
          </button>
          <button
            onClick={() => setActiveTab('main')}
            className={`flex-1 py-1 text-xs font-bold rounded-lg transition-colors ${
              activeTab === 'main' ? 'bg-white text-indigo-600 shadow-2xs' : 'text-slate-600'
            }`}
          >
            main.dart
          </button>
          <button
            onClick={() => setActiveTab('pubspec')}
            className={`flex-1 py-1 text-xs font-bold rounded-lg transition-colors ${
              activeTab === 'pubspec' ? 'bg-white text-indigo-600 shadow-2xs' : 'text-slate-600'
            }`}
          >
            pubspec.yaml
          </button>
          <button
            onClick={() => setActiveTab('readme')}
            className={`flex-1 py-1 text-xs font-bold rounded-lg transition-colors ${
              activeTab === 'readme' ? 'bg-white text-indigo-600 shadow-2xs' : 'text-slate-600'
            }`}
          >
            README
          </button>
        </div>

        {/* Code Content Container */}
        <div className="flex-1 my-3 bg-slate-950 rounded-2xl p-3 overflow-y-auto text-[11px] font-mono text-emerald-300 leading-relaxed shadow-inner">
          <pre className="whitespace-pre">{getCurrentCode()}</pre>
        </div>

        {/* Action Buttons */}
        <div className="flex items-center space-x-2 pt-1 border-t border-slate-100 flex-shrink-0">
          <button
            onClick={handleCopy}
            className="flex-1 py-2 rounded-xl bg-slate-100 hover:bg-slate-200 text-slate-700 text-xs font-bold flex items-center justify-center space-x-1.5 transition-colors"
          >
            {copied ? <Check className="w-3.5 h-3.5 text-emerald-600" /> : <Copy className="w-3.5 h-3.5" />}
            <span>{copied ? 'Tersalin!' : 'Salin Kode'}</span>
          </button>

          <button
            onClick={handleDownloadFile}
            className="flex-1 py-2 rounded-xl bg-emerald-600 hover:bg-emerald-700 text-white text-xs font-bold flex items-center justify-center space-x-1.5 shadow-md shadow-emerald-600/20 transition-colors"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Unduh File</span>
          </button>
        </div>

      </div>
    </div>
  );
};
