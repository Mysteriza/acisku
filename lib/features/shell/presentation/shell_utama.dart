import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../assistant/presentation/assistant_page.dart';
import '../../home/presentation/home_page.dart';
import '../../reports/presentation/reports_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../../transactions/presentation/add_transaction_page.dart';
import '../../../core/theme/metrics.dart';

/// Kerangka bawah: Beranda, Asisten, Tambah, Laporan, Pengaturan.
class ShellUtama extends ConsumerStatefulWidget {
  const ShellUtama({super.key});

  @override
  ConsumerState<ShellUtama> createState() => _ShellUtamaState();
}

class _ShellUtamaState extends ConsumerState<ShellUtama> {
  int _indeks = 0;

  void _bukaTambah() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const AddTransactionPage(),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _indeks,
        children: const [
          HomePage(),
          AssistantPage(),
          ReportsPage(),
          SettingsPage(),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _bukaTambah,
        tooltip: 'Tambah transaksi',
        child: const Icon(Icons.add, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: Spacing.sm,
        padding: EdgeInsets.zero,
        height: 68,
        child: Row(
          children: [
            _ItemNav(
              ikon: Icons.home_outlined,
              ikonAktif: Icons.home,
              label: 'Beranda',
              aktif: _indeks == 0,
              onTap: () => setState(() => _indeks = 0),
            ),
            _ItemNav(
              ikon: Icons.auto_awesome_outlined,
              ikonAktif: Icons.auto_awesome,
              label: 'Asisten',
              aktif: _indeks == 1,
              onTap: () => setState(() => _indeks = 1),
            ),
            const SizedBox(width: 64),
            _ItemNav(
              ikon: Icons.bar_chart_outlined,
              ikonAktif: Icons.bar_chart,
              label: 'Laporan',
              aktif: _indeks == 2,
              onTap: () => setState(() => _indeks = 2),
            ),
            _ItemNav(
              ikon: Icons.settings_outlined,
              ikonAktif: Icons.settings,
              label: 'Pengaturan',
              aktif: _indeks == 3,
              onTap: () => setState(() => _indeks = 3),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemNav extends StatelessWidget {
  const _ItemNav({
    required this.ikon,
    required this.ikonAktif,
    required this.label,
    required this.aktif,
    required this.onTap,
  });

  final IconData ikon;
  final IconData ikonAktif;
  final String label;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = aktif
        ? tema.colorScheme.primary
        : tema.colorScheme.onSurfaceVariant;

    return Expanded(
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(aktif ? ikonAktif : ikon, size: 22, color: warna),
            const SizedBox(height: 2),
            Text(
              label,
              style: tema.textTheme.labelMedium?.copyWith(
                color: warna,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
