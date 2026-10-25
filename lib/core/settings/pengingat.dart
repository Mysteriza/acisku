/// Satu pengingat harian.
///
/// Disimpan sebagai daftar JSON di `app_meta`, sehingga pengguna bisa punya
/// banyak pengingat dalam satu hari (pagi, siang, malam) tanpa perubahan skema
/// database.
class Pengingat {
  const Pengingat({
    required this.id,
    required this.jam,
    required this.menit,
    required this.pesan,
    this.aktif = true,
  });

  final String id;
  final int jam;
  final int menit;
  final String pesan;
  final bool aktif;

  /// Menit sejak tengah malam; dipakai untuk mengurutkan jadwal.
  int get menitHariIni => jam * 60 + menit;

  Pengingat salin({int? jam, int? menit, String? pesan, bool? aktif}) =>
      Pengingat(
        id: id,
        jam: jam ?? this.jam,
        menit: menit ?? this.menit,
        pesan: pesan ?? this.pesan,
        aktif: aktif ?? this.aktif,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'jam': jam,
    'menit': menit,
    'pesan': pesan,
    'aktif': aktif,
  };

  /// Membaca satu entri; `null` bila datanya rusak supaya satu entri yang cacat
  /// tidak menghapus seluruh daftar.
  static Pengingat? dari(Object? data) {
    if (data is! Map) return null;
    final id = data['id'];
    if (id is! String || id.isEmpty) return null;

    final jam = data['jam'];
    final menit = data['menit'];
    if (jam is! int || menit is! int) return null;

    return Pengingat(
      id: id,
      jam: jam.clamp(0, 23),
      menit: menit.clamp(0, 59),
      pesan: data['pesan'] is String ? data['pesan'] as String : '',
      aktif: data['aktif'] is bool ? data['aktif'] as bool : true,
    );
  }
}
