import 'dart:convert';

import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/services/notifications/penafsir_bank.dart';
import 'package:flutter_test/flutter_test.dart';

/// Notifikasi bank yang dibaca harus menghasilkan nominal dan jenis yang
/// benar. Contoh teks diambil apa adanya dari notifikasi Jago di perangkat.
void main() {
  group('Jago', () {
    test('pembayaran dibaca sebagai pengeluaran', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks:
            'Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN. Butuh '
            'bantuan? Silakan Tanya Jago di 1500 746.',
      );

      expect(hasil, isNotNull);
      expect(hasil!.nominal, 39000);
      expect(hasil.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.lawan, 'TIANLALA PAHLAWAN');
      expect(hasil.ragu, isFalse);
    });

    test('spasi setelah Rp tidak mengubah hasil', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks: 'Kamu telah membayar Rp15.000 ke Jualan makanan.',
      );

      expect(hasil!.nominal, 15000);
      expect(hasil.lawan, 'Jualan makanan');
    });

    test('uang masuk dibaca sebagai pemasukan', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks: 'Kamu telah menerima Rp 250.000 dari BUDI SANTOSO.',
      );

      expect(hasil!.nominal, 250000);
      expect(hasil.tipe, TipeTransaksi.pemasukan);
      expect(hasil.lawan, 'BUDI SANTOSO');
    });

    test('notifikasi ringkasan grup diabaikan', () {
      expect(
        PenafsirBank.tafsir(
          aplikasi: 'Jago',
          judul: 'Jago',
          teks: '3 notifikasi',
        ),
        isNull,
      );
    });
  });

  group('BRI', () {
    test('notifikasi debit dibaca sebagai pengeluaran', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks:
            'Transaksi Debit Rp50.000,00 di merchant ATM BERSAMA. '
            'Saldo Rp1.234.567.',
      );

      expect(hasil!.nominal, 50000);
      expect(hasil.tipe, TipeTransaksi.pengeluaran);
    });

    test('notifikasi kredit dibaca sebagai pemasukan', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks: 'Transaksi Kredit Rp 1.500.000 dari PT GAJI SEJAHTERA.',
      );

      expect(hasil!.nominal, 1500000);
      expect(hasil.tipe, TipeTransaksi.pemasukan);
    });
  });

  group('penolakan', () {
    test('teks tanpa nominal diabaikan', () {
      expect(
        PenafsirBank.tafsir(
          aplikasi: 'Jago',
          judul: 'Jago',
          teks: 'Jangan lupa verifikasi akunmu.',
        ),
        isNull,
      );
    });

    test('nominal nol diabaikan', () {
      expect(
        PenafsirBank.tafsir(
          aplikasi: 'Jago',
          judul: 'Jago',
          teks: 'Kamu telah membayar Rp 0 ke TOKO.',
        ),
        isNull,
      );
    });

    test('tanpa kata penanda ditandai ragu', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks: 'Transaksi Rp 75.000 berhasil.',
      );

      expect(hasil, isNotNull);
      expect(hasil!.ragu, isTrue);
    });
  });

  group('dompet', () {
    Dompet dompet(String id, String nama) => Dompet(
      id: id,
      nama: nama,
      tipe: TipeDompet.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 0,
      urutan: 0,
      diarsipkan: false,
      dibuatPada: 0,
      diubahPada: 0,
    );

    test('nama dompet yang memuat nama bank dipilih', () {
      const kandidat = KandidatBank(
        aplikasi: 'Jago',
        nominal: 39000,
        tipe: TipeTransaksi.pengeluaran,
      );

      expect(
        kandidat.dompetCocok([dompet('a', 'Tunai'), dompet('b', 'Bank Jago')]),
        'b',
      );
    });

    test('dua dompet mirip membuat pilihan dikosongkan', () {
      const kandidat = KandidatBank(
        aplikasi: 'BRI',
        nominal: 50000,
        tipe: TipeTransaksi.pengeluaran,
      );

      expect(
        kandidat.dompetCocok([dompet('a', 'BRI'), dompet('b', 'BRI Gaji')]),
        isNull,
      );
    });

    test('tidak ada yang cocok', () {
      const kandidat = KandidatBank(
        aplikasi: 'Jago',
        nominal: 39000,
        tipe: TipeTransaksi.pengeluaran,
      );

      expect(kandidat.dompetCocok([dompet('a', 'Tunai')]), isNull);
    });
  });

  group('JSON dari sisi Android', () {
    test('kandidat dibaca lengkap', () {
      final hasil = KandidatBank.dariJson(
        jsonEncode({
          'paket': 'com.jago.digitalBanking',
          'aplikasi': 'Jago',
          'judul': 'Jago',
          'teks': 'Kamu telah membayar Rp 39.000 ke TOKO.',
          'nominal': 39000,
          'tipe': 'keluar',
          'ragu': false,
          'lawan': 'TOKO',
          'waktu': 1,
        }),
      );

      expect(hasil, isNotNull);
      expect(hasil!.aplikasi, 'Jago');
      expect(hasil.nominal, 39000);
      expect(hasil.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.lawan, 'TOKO');
    });

    test('JSON rusak dianggap tidak ada kandidat', () {
      expect(KandidatBank.dariJson('{bukan json'), isNull);
      expect(KandidatBank.dariJson('[]'), isNull);
    });

    test('nominal tidak sah ditolak', () {
      expect(
        KandidatBank.dariJson(
          jsonEncode({'aplikasi': 'Jago', 'nominal': 0, 'tipe': 'keluar'}),
        ),
        isNull,
      );
    });
  });
}
