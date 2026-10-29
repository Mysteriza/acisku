import 'dart:async';

import '../../core/errors/failure.dart';
import 'pengirim_ai.dart';
import 'sumber_ai.dart';
import 'sumber_ai_repository.dart';

/// Satu sumber yang sedang dilewati karena baru saja gagal.
class _Jeda {
  const _Jeda(this.sampai);

  final DateTime sampai;
}

/// Mengirim pertanyaan ke sumber AI menurut urutan, berpindah bila gagal.
///
/// Dua aturan yang menentukan bentuknya:
/// - **Urutan daftar = urutan percobaan.** Pengguna bisa mengatur sendiri mana
///   yang didahulukan.
/// - **Sumber yang baru gagal dilewati sebentar**, bukan dicoba pada setiap
///   pesan. Tanpa jeda, satu kunci yang kuotanya habis akan memperlambat setiap
///   pertanyaan sesudahnya.
///
/// Hanya ada satu jalur: daftar sumber. Tidak ada lagi kunci Google tunggal
/// terpisah — Google adalah salah satu penyedia di daftar, sama seperti yang
/// lain.
class RotasiAi {
  RotasiAi({
    required this.sumber,
    required this.pengirim,
    DateTime Function()? sekarang,
  }) : _sekarang = sekarang ?? DateTime.now;

  final SumberAiRepository sumber;
  final PengirimAi pengirim;
  final DateTime Function() _sekarang;

  final Map<String, _Jeda> _jeda = {};

  /// `true` bila ada minimal satu sumber yang bisa dipakai.
  Future<bool> adaYangSiap() async => (await sumber.siapPakai()).isNotEmpty;

  Future<JawabanAi> tanya({required PermintaanAi permintaan}) async {
    final daftar = await sumber.siapPakai();
    if (daftar.isEmpty) {
      throw const AiFailure(
        'Belum ada sumber AI yang bisa dipakai. Tambahkan kuncinya di '
        'Pengaturan → Sumber AI.',
      );
    }

    final pesanGalat = <String>[];
    final waktu = _sekarang();

    for (final kandidat in daftar) {
      final jeda = _jeda[kandidat.id];
      if (jeda != null && jeda.sampai.isAfter(waktu)) continue;

      final kunci = await sumber.kunci(kandidat.id);
      if (kunci == null) continue;

      try {
        final teks = await pengirim.kirim(
          sumber: kandidat,
          kunci: kunci,
          permintaan: permintaan,
        );
        _jeda.remove(kandidat.id);
        return JawabanAi(teks: teks, sumber: kandidat);
      } on GalatSumberAi catch (galat) {
        _jeda[kandidat.id] = _Jeda(
          waktu.add(Duration(seconds: galat.jedaDetik ?? 60)),
        );
        pesanGalat.add('${kandidat.label}: ${galat.pesan}');
        if (!galat.cobaLain) break;
      }
    }

    if (pesanGalat.isEmpty) {
      throw const AiFailure(
        'Semua sumber AI sedang jeda setelah gagal. Coba lagi beberapa saat.',
      );
    }
    // Pesan pertama yang paling berguna bagi pengguna; sisanya menjelaskan
    // bahwa sumber lain juga dicoba — jangan menyembunyikan itu.
    throw AiFailure(
      pesanGalat.length == 1
          ? pesanGalat.first
          : '${pesanGalat.first}\n\nSumber lain juga dicoba: '
                '${pesanGalat.skip(1).join(' · ')}',
    );
  }

  /// Menguji satu sumber tanpa mengubah urutan atau jeda.
  Future<void> uji(SumberAi sumber, String kunci) async {
    await pengirim.kirim(
      sumber: sumber,
      kunci: kunci,
      permintaan: const PermintaanAi(
        prompt: 'Balas dengan satu kata: siap.',
        maxToken: 16,
      ),
    );
  }
}
