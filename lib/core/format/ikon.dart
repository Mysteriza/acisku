import 'package:flutter/material.dart';

/// Nama ikon disimpan di database, bukan kode titik kode, supaya data tetap
/// terbaca bila Material Icons berubah.
const Map<String, IconData> _peta = {
  // Kategori pengeluaran
  'restaurant': Icons.restaurant_outlined,
  'directions_car': Icons.directions_car_outlined,
  'shopping_bag': Icons.shopping_bag_outlined,
  'receipt_long': Icons.receipt_long_outlined,
  'medical_services': Icons.medical_services_outlined,
  'movie': Icons.movie_outlined,
  'school': Icons.school_outlined,
  'home': Icons.home_outlined,
  // Kategori pemasukan
  'payments': Icons.payments_outlined,
  'card_giftcard': Icons.card_giftcard_outlined,
  'trending_up': Icons.trending_up,
  'redeem': Icons.redeem_outlined,
  'more_horiz': Icons.more_horiz,
  // Dompet
  'wallet': Icons.account_balance_wallet_outlined,
  'bank': Icons.account_balance_outlined,
  'ewallet': Icons.smartphone_outlined,
  'cash': Icons.payments_outlined,
  'savings': Icons.savings_outlined,
  'flight': Icons.flight_takeoff_outlined,
  'laptop': Icons.laptop_mac_outlined,
  'two_wheeler': Icons.two_wheeler_outlined,
};

/// Ikon yang bisa dipilih pengguna saat membuat dompet atau kategori.
const List<String> ikonTersedia = [
  'wallet',
  'cash',
  'bank',
  'ewallet',
  'savings',
  'shopping_bag',
  'restaurant',
  'directions_car',
  'two_wheeler',
  'receipt_long',
  'medical_services',
  'movie',
  'school',
  'home',
  'flight',
  'laptop',
  'payments',
  'card_giftcard',
  'trending_up',
  'redeem',
  'more_horiz',
];

IconData ikonDari(String nama) => _peta[nama] ?? Icons.category_outlined;
