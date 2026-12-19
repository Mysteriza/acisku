import 'dart:convert';

import 'package:acisku/core/db/app_database.dart';
import 'package:acisku/core/db/tables.dart';
import 'package:acisku/services/notifications/bank_parser.dart';
import 'package:flutter_test/flutter_test.dart';

/// The bank notification that is read must produce the nominal and type
/// right. Example text taken as is from Jago notifications on the device.
void main() {
  group('Jago', () {
    test('pembayaran dibaca sebagai pengeluaran', () {
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text:
            'Kamu telah membayar Rp 39.000 ke TIANLALA PAHLAWAN. Butuh '
            'bantuan? Silakan Tanya Jago di 1500 746.',
      );

      expect(results, isNotNull);
      expect(results!.nominal, 39000);
      expect(results.tipe, TransactionType.expense);
      expect(results.counterparty, 'TIANLALA PAHLAWAN');
      expect(results.doubtful, isFalse);
    });

    test('spasi setelah Rp tidak mengubah hasil', () {
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text: 'Kamu telah membayar Rp15.000 ke Jualan makanan.',
      );

      expect(results!.nominal, 15000);
      expect(results.counterparty, 'Jualan makanan');
    });

    test('uang masuk dibaca sebagai pemasukan', () {
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text: 'Kamu telah menerima Rp 250.000 dari BUDI SANTOSO.',
      );

      expect(results!.nominal, 250000);
      expect(results.tipe, TransactionType.income);
      expect(results.counterparty, 'BUDI SANTOSO');
    });

    test('dana masuk tanpa spasi setelah Rp', () {
      // Original example from the device: "You received IDR 20,000 from GoPay."
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text:
            'Kamu menerima Rp20.000 dari GoPay.\nButuh bantuan? Silakan Tanya '
            'Jago di 1500 746.',
      );

      expect(results, isNotNull);
      expect(results!.nominal, 20000);
      expect(results.tipe, TransactionType.income);
      expect(results.counterparty, 'GoPay');
      expect(results.doubtful, isFalse);
    });

    test('notifikasi ringkasan grup diabaikan', () {
      expect(
        ParserBank.parse(app: 'Jago', title: 'Jago', text: '3 notifikasi'),
        isNull,
      );
    });
  });

  group('top up dibaca dari kata depan', () {
    // Original example of the device: top up ShopeePay using Jago balance.
    test('top up ke seseorang adalah pengeluaran', () {
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text:
            'Kamu telah melakukan top up Rp27.500 ke Rifqi Fachriza Sukmana. '
            'Butuh bantuan? Silakan Tanya Jago di 1500 746.',
      );

      expect(results, isNotNull);
      expect(results!.nominal, 27500);
      expect(results.tipe, TransactionType.expense);
      expect(results.income, isFalse);
      expect(results.counterparty, 'Rifqi Fachriza Sukmana');
      expect(results.doubtful, isFalse);
    });

    test('top up dari bank lain ke rekening ini adalah pemasukan', () {
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text: 'Top up Rp100.000 dari BCA berhasil.',
      );

      expect(results!.nominal, 100000);
      expect(results.tipe, TransactionType.income);
      // Initial notes may contain a verb after them; Note column is possible
      // edited by the user before saving, the important thing is that the direction is correct.
      expect(results.counterparty, contains('BCA'));
      expect(results.doubtful, isFalse);
    });

    test('top up tanpa kata depan ditandai ragu', () {
      // There is no basis for choosing a direction; the user decides.
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text: 'Top up Rp50.000 berhasil.',
      );

      expect(results!.tipe, TransactionType.expense);
      expect(results.doubtful, isTrue);
    });

    test('kata arah yang tegas menang atas top up', () {
      // "pay" must not be defeated by "top up" which appears later.
      final results = ParserBank.parse(
        app: 'Jago',
        title: 'Jago',
        text: 'Kamu telah membayar Rp30.000 untuk top up GoPay.',
      );

      expect(results!.tipe, TransactionType.expense);
      expect(results.doubtful, isFalse);
    });
  });

  group('BRI', () {
    test('notifikasi debit dibaca sebagai pengeluaran', () {
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text:
            'Transaksi Debit Rp50.000,00 di merchant ATM BERSAMA. '
            'Saldo Rp1.234.567.',
      );

      expect(results!.nominal, 50000);
      expect(results.tipe, TransactionType.expense);
    });

    test('notifikasi kredit dibaca sebagai pemasukan', () {
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text: 'Transaksi Kredit Rp 1.500.000 dari PT GAJI SEJAHTERA.',
      );

      expect(results!.nominal, 1500000);
      expect(results.tipe, TransactionType.income);
    });

    test('dana keluar BRI: nominal benar, catatan dikosongkan', () {
      // Original example of the device.
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text:
            'Sobat BRI! Dana Rp750 keluar dari rekening 123456789012345 pada '
            '04/12/2025 18:55:47 KET.:0800000000|1SMS|01/12/2025-01/12/2025',
      );

      expect(results, isNotNull);
      expect(results!.nominal, 750);
      expect(results.tipe, TransactionType.expense);
      expect(results.doubtful, isFalse);
      // The account number is not the counterparty to the transaction.
      expect(results.counterparty, isNull);
    });

    test('dana masuk BRI dibaca sebagai pemasukan tanpa lawan rekening', () {
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text:
            'Sobat BRI! Dana Rp250.000 masuk ke rekening 123456789012345 pada '
            '05/12/2025 09:12:33 KET.:0800000000|1SMS|',
      );

      expect(results!.nominal, 250000);
      expect(results.tipe, TransactionType.income);
      expect(results.counterparty, isNull);
    });

    test('saldo sesudah nominal tidak tertukar', () {
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text: 'Dana Rp50.000 keluar dari rekening 1234. Saldo Rp1.950.000.',
      );

      expect(results!.nominal, 50000);
    });

    test('notifikasi yang hanya menyebut saldo diabaikan', () {
      expect(
        ParserBank.parse(
          app: 'BRI',
          title: 'BRImo',
          text: 'Saldo rekening Anda Rp1.234.567.',
        ),
        isNull,
      );
    });
  });

  group('penolakan', () {
    test('teks tanpa nominal diabaikan', () {
      expect(
        ParserBank.parse(
          app: 'Jago',
          title: 'Jago',
          text: 'Jangan lupa verifikasi akunmu.',
        ),
        isNull,
      );
    });

    test('nominal nol diabaikan', () {
      expect(
        ParserBank.parse(
          app: 'Jago',
          title: 'Jago',
          text: 'Kamu telah membayar Rp 0 ke TOKO.',
        ),
        isNull,
      );
    });

    test('tanpa kata penanda ditandai ragu', () {
      final results = ParserBank.parse(
        app: 'BRI',
        title: 'BRImo',
        text: 'Transaksi Rp 75.000 berhasil.',
      );

      expect(results, isNotNull);
      expect(results!.doubtful, isTrue);
    });
  });

  group('dompet', () {
    Wallet wallet(String id, String nama) => Wallet(
      id: id,
      nama: nama,
      tipe: WalletType.bank,
      saldoAwal: 0,
      ikon: 'wallet',
      warna: 0,
      urutan: 0,
      diarsipkan: false,
      dibuatPada: 0,
      diubahPada: 0,
    );

    test('nama dompet yang memuat nama bank dipilih', () {
      const candidate = CandidateBank(
        app: 'Jago',
        nominal: 39000,
        tipe: TransactionType.expense,
      );

      expect(
        candidate.walletSuitable([
          wallet('a', 'Tunai'),
          wallet('b', 'Bank Jago'),
        ]),
        'b',
      );
    });

    test('dua dompet mirip membuat pilihan dikosongkan', () {
      const candidate = CandidateBank(
        app: 'BRI',
        nominal: 50000,
        tipe: TransactionType.expense,
      );

      expect(
        candidate.walletSuitable([wallet('a', 'BRI'), wallet('b', 'BRI Gaji')]),
        isNull,
      );
    });

    test('tidak ada yang cocok', () {
      const candidate = CandidateBank(
        app: 'Jago',
        nominal: 39000,
        tipe: TransactionType.expense,
      );

      expect(candidate.walletSuitable([wallet('a', 'Tunai')]), isNull);
    });
  });

  group('JSON dari sisi Android', () {
    test('kandidat dibaca lengkap', () {
      final results = CandidateBank.fromJson(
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

      expect(results, isNotNull);
      expect(results!.app, 'Jago');
      expect(results.nominal, 39000);
      expect(results.tipe, TransactionType.expense);
      expect(results.counterparty, 'TOKO');
    });

    test('JSON rusak dianggap tidak ada kandidat', () {
      expect(CandidateBank.fromJson('{bukan json'), isNull);
      expect(CandidateBank.fromJson('[]'), isNull);
    });

    test('nominal tidak sah ditolak', () {
      expect(
        CandidateBank.fromJson(
          jsonEncode({'aplikasi': 'Jago', 'nominal': 0, 'tipe': 'keluar'}),
        ),
        isNull,
      );
    });
  });
}
