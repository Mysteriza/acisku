import 'package:intl/intl.dart';

import '../db/tables.dart';

/// The HEX code `#RRGGBB` of the color stored as an ARGB integer.
///
/// Used wallets and categories so that the color summary on the form is always
/// same shape.
String hexColor(int warna) {
  final rgb = warna & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

final NumberFormat _separatorThousands = NumberFormat.decimalPattern('id_ID');

/// Rupiah nominal without decimals.
///
/// `1000000` becomes `Rp1.000.000`, `-25000` becomes `-Rp25.000`.
String formatRupiah(int nilai, {bool withSymbol = true}) {
  final text = _separatorThousands.format(nilai.abs());
  final inti = withSymbol ? 'Rp$text' : text;
  return nilai < 0 ? '-$inti' : inti;
}

/// Converts free text to nominal.
///
/// Accepts `Rp 1.000.000`, `1.000.000`, or `1000000`. Return
/// `null` if there are no digits at all.
int? parseRupiah(String text) {
  final clean = text.replaceAll(RegExp(r'[^0-9-]'), '');
  if (clean.isEmpty || clean == '-' || clean == '--') return null;
  return int.tryParse(clean);
}

/// Marked nominal for transaction list: `+Rp25.000`, `-Rp9.500`.
String formatRupiahMarked(int nilai, {required bool income}) {
  final sign = income ? '+' : '-';
  return '$sign${formatRupiah(nilai.abs())}';
}

/// All Acisku dates use Indonesian locale. `initializeDateFormatting`
/// must be called once on `main()` before this formatter is used.
const String kLocaleId = 'id_ID';

/// `25 Oktober 2026`
String formatDateLength(DateTime time) =>
    DateFormat('d MMMM yyyy', kLocaleId).format(time);

/// `25 Okt`
String formatDateShort(DateTime time) =>
    DateFormat('d MMM', kLocaleId).format(time);

/// `14.05`, 24 hour format with dot separator.
String formatHour(DateTime time) => DateFormat('HH.mm', kLocaleId).format(time);

/// `Sabtu, 25 Oktober 2026`
String formatDateComplete(DateTime time) =>
    DateFormat('EEEE, d MMMM yyyy', kLocaleId).format(time);

/// Early local day.
DateTime startDay(DateTime time) => DateTime(time.year, time.month, time.day);

/// Local end of day, inclusive down to the last millisecond.
DateTime endDay(DateTime time) =>
    DateTime(time.year, time.month, time.day, 23, 59, 59, 999);

/// The distance of calendar days between two times, ignoring the time of day.
int differenceDay(DateTime from, DateTime to) =>
    startDay(to).difference(startDay(from)).inDays;

/// Day label for list header: `Hari ini`, `Kemarin`, or full date.
String labelDay(DateTime time, {DateTime? now}) {
  final acuan = now ?? DateTime.now();
  final distance = differenceDay(time, acuan);
  return switch (distance) {
    0 => 'Hari ini',
    1 => 'Kemarin',
    2 => 'Kemarin lusa',
    _ => formatDateComplete(time),
  };
}

/// The name of the wallet type to display. The values ​​stored in the database are persistent
/// short code (`ewallet`), so the label doesn't change even if the UI text is changed.
const Map<String, String> labelTypeWallet = {
  WalletType.cash: 'Tunai',
  WalletType.bank: 'Bank',
  WalletType.ewallet: 'E-Wallet',
  WalletType.other: 'Lainnya',
};

/// Wallet type label; Unknown values are returned as is so that the data
/// remains unreadable for a long time.
String labelType(String tipe) => labelTypeWallet[tipe] ?? tipe;
