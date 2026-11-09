import 'dart:async';

/// Meneruskan nilai terakhir setelah [jeda] tanpa perubahan baru.
///
/// Dipakai untuk pemicu hitung ulang: satu aksi pengguna sering mengubah
/// beberapa tabel sekaligus (dompet, transaksi, kategori), dan setiap perubahan
/// memicu perhitungan penuh. Tanpa penundaan, satu penyimpanan bisa dihitung
/// lima kali.
///
/// Nilai **pertama** diteruskan seketika kecuali [segeraPertama] dimatikan:
/// layar yang baru dibuka tidak boleh menunggu jeda hanya karena tidak ada
/// perubahan sesudahnya.
Stream<T> tundaPerubahan<T>(
  Stream<T> sumber,
  Duration jeda, {
  bool segeraPertama = true,
}) {
  late StreamController<T> kendali;
  StreamSubscription<T>? langganan;
  Timer? timer;
  T? tertunda;
  var adaTertunda = false;
  var sudahAdaYangDikirim = false;

  void kirimSekarang() {
    timer?.cancel();
    timer = null;
    if (!adaTertunda) return;
    adaTertunda = false;
    sudahAdaYangDikirim = true;
    kendali.add(tertunda as T);
  }

  kendali = StreamController<T>(
    onListen: () {
      langganan = sumber.listen(
        (nilai) {
          tertunda = nilai;
          adaTertunda = true;
          if (segeraPertama && !sudahAdaYangDikirim) {
            kirimSekarang();
            return;
          }
          timer?.cancel();
          timer = Timer(jeda, kirimSekarang);
        },
        onError: kendali.addError,
        onDone: () {
          timer?.cancel();
          timer = null;
          // Nilai terakhir tetap dikirim supaya pemakai tidak kehilangan
          // keadaan akhir hanya karena stream sumber sudah ditutup.
          if (adaTertunda) {
            adaTertunda = false;
            kendali.add(tertunda as T);
          }
          kendali.close();
        },
      );
    },
    onPause: () => langganan?.pause(),
    onResume: () => langganan?.resume(),
    onCancel: () {
      timer?.cancel();
      timer = null;
      return langganan?.cancel();
    },
  );

  return kendali.stream;
}
