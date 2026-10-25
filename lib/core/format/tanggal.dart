import 'package:intl/intl.dart';

/// Semua tanggal Acisku memakai locale Indonesia. `initializeDateFormatting`
/// harus dipanggil sekali di `main()` sebelum formatter ini dipakai.
const String kLocaleId = 'id_ID';

/// `25 Oktober 2026`
String formatTanggalPanjang(DateTime waktu) =>
    DateFormat('d MMMM yyyy', kLocaleId).format(waktu);

/// `25 Okt`
String formatTanggalPendek(DateTime waktu) =>
    DateFormat('d MMM', kLocaleId).format(waktu);

/// `Oktober 2026`
String formatBulanTahun(DateTime waktu) =>
    DateFormat('MMMM yyyy', kLocaleId).format(waktu);

/// `14.05`, format 24 jam dengan pemisah titik.
String formatJam(DateTime waktu) =>
    DateFormat('HH.mm', kLocaleId).format(waktu);

/// `Sabtu, 25 Oktober 2026`
String formatTanggalLengkap(DateTime waktu) =>
    DateFormat('EEEE, d MMMM yyyy', kLocaleId).format(waktu);

/// Awal hari lokal.
DateTime awalHari(DateTime waktu) =>
    DateTime(waktu.year, waktu.month, waktu.day);

/// Akhir hari lokal, inklusif sampai milidetik terakhir.
DateTime akhirHari(DateTime waktu) =>
    DateTime(waktu.year, waktu.month, waktu.day, 23, 59, 59, 999);

/// Jarak hari kalender antara dua waktu, mengabaikan jam.
int selisihHari(DateTime dari, DateTime ke) =>
    awalHari(ke).difference(awalHari(dari)).inDays;

/// Label hari untuk kepala daftar: `Hari ini`, `Kemarin`, atau tanggal lengkap.
String labelHari(DateTime waktu, {DateTime? sekarang}) {
  final acuan = sekarang ?? DateTime.now();
  final jarak = selisihHari(waktu, acuan);
  return switch (jarak) {
    0 => 'Hari ini',
    1 => 'Kemarin',
    2 => 'Kemarin lusa',
    _ => formatTanggalLengkap(waktu),
  };
}
