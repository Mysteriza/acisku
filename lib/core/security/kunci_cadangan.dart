import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backup/cadangan_kripto.dart';

/// Kunci cadangan untuk sesi yang sedang terbuka.
///
/// Kunci diturunkan dari PIN saat pengguna membuka aplikasi (atau membuat PIN),
/// lalu disimpan di memori saja — tidak pernah ke disk dan tidak ikut ke
/// cadangan. Dengan begitu mencadangkan tidak perlu meminta PIN berulang kali,
/// tetapi kuncinya hilang begitu aplikasi dikunci atau ditutup.
class KunciCadanganSesi extends Notifier<KunciCadangan?> {
  @override
  KunciCadangan? build() => null;

  void simpan(KunciCadangan kunci) => state = kunci;

  void lupakan() => state = null;
}

final kunciCadanganProvider =
    NotifierProvider<KunciCadanganSesi, KunciCadangan?>(KunciCadanganSesi.new);
