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

    test('dana masuk tanpa spasi setelah Rp', () {
      // Contoh asli dari perangkat: "Kamu menerima Rp20.000 dari GoPay."
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks:
            'Kamu menerima Rp20.000 dari GoPay.\nButuh bantuan? Silakan Tanya '
            'Jago di 1500 746.',
      );

      expect(hasil, isNotNull);
      expect(hasil!.nominal, 20000);
      expect(hasil.tipe, TipeTransaksi.pemasukan);
      expect(hasil.lawan, 'GoPay');
      expect(hasil.ragu, isFalse);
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

  group('top up dibaca dari kata depan', () {
    // Contoh asli dari perangkat: top up ShopeePay memakai saldo Jago.
    test('top up ke seseorang adalah pengeluaran', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks:
            'Kamu telah melakukan top up Rp27.500 ke Rifqi Fachriza Sukmana. '
            'Butuh bantuan? Silakan Tanya Jago di 1500 746.',
      );

      expect(hasil, isNotNull);
      expect(hasil!.nominal, 27500);
      expect(hasil.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.pemasukan, isFalse);
      expect(hasil.lawan, 'Rifqi Fachriza Sukmana');
      expect(hasil.ragu, isFalse);
    });

    test('top up dari bank lain ke rekening ini adalah pemasukan', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks: 'Top up Rp100.000 dari BCA berhasil.',
      );

      expect(hasil!.nominal, 100000);
      expect(hasil.tipe, TipeTransaksi.pemasukan);
      // Catatan awal boleh memuat kata kerja di belakangnya; kolom catatan bisa
      // disunting pengguna sebelum disimpan, yang penting arahnya benar.
      expect(hasil.lawan, contains('BCA'));
      expect(hasil.ragu, isFalse);
    });

    test('top up tanpa kata depan ditandai ragu', () {
      // Tidak ada dasar untuk memilih arah; pengguna yang memutuskan.
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks: 'Top up Rp50.000 berhasil.',
      );

      expect(hasil!.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.ragu, isTrue);
    });

    test('kata arah yang tegas menang atas top up', () {
      // "membayar" tidak boleh kalah oleh "top up" yang muncul lebih akhir.
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'Jago',
        judul: 'Jago',
        teks: 'Kamu telah membayar Rp30.000 untuk top up GoPay.',
      );

      expect(hasil!.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.ragu, isFalse);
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

    test('dana keluar BRI: nominal benar, catatan dikosongkan', () {
      // Contoh asli dari perangkat.
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks:
            'Sobat BRI! Dana Rp750 keluar dari rekening 123456789012345 pada '
            '04/12/2025 18:55:47 KET.:0800000000|1SMS|01/12/2025-01/12/2025',
      );

      expect(hasil, isNotNull);
      expect(hasil!.nominal, 750);
      expect(hasil.tipe, TipeTransaksi.pengeluaran);
      expect(hasil.ragu, isFalse);
      // Nomor rekening bukan lawan transaksi.
      expect(hasil.lawan, isNull);
    });

    test('dana masuk BRI dibaca sebagai pemasukan tanpa lawan rekening', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks:
            'Sobat BRI! Dana Rp250.000 masuk ke rekening 123456789012345 pada '
            '05/12/2025 09:12:33 KET.:0800000000|1SMS|',
      );

      expect(hasil!.nominal, 250000);
      expect(hasil.tipe, TipeTransaksi.pemasukan);
      expect(hasil.lawan, isNull);
    });

    test('saldo sesudah nominal tidak tertukar', () {
      final hasil = PenafsirBank.tafsir(
        aplikasi: 'BRI',
        judul: 'BRImo',
        teks: 'Dana Rp50.000 keluar dari rekening 1234. Saldo Rp1.950.000.',
      );

      expect(hasil!.nominal, 50000);
    });

    test('notifikasi yang hanya menyebut saldo diabaikan', () {
      expect(
        PenafsirBank.tafsir(
          aplikasi: 'BRI',
          judul: 'BRImo',
          teks: 'Saldo rekening Anda Rp1.234.567.',
        ),
        isNull,
      );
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
