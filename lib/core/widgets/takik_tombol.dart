import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Takik bilah navigasi yang mengikuti ukuran **dan** posisi tombol tambah.
///
/// `CircularNotchedRectangle` bawaan selalu menaruh lengkungan tepat di tepi
/// atas bilah dan memakai lebar tamu apa adanya, sehingga tombol yang
/// diperbesar atau diturunkan tidak lagi diikuti lekukannya. Di sini pusat
/// lengkungan diletakkan di `host.top + turun` dengan jari-jari [radius] +
/// [margin], jadi busur selalu menempel rapi di sekeliling tombol.
class TakikTombol extends NotchedShape {
  const TakikTombol({
    required this.radius,
    required this.turun,
    this.margin = 8,
    this.sudutAtas = 28,
  });

  /// Jari-jari tombol tambah.
  final double radius;

  /// Jarak pusat tombol dari tepi atas bilah. Positif berarti tombol turun.
  final double turun;

  /// Ruang bebas antara tepi tombol dan tepi takik.
  final double margin;

  /// Sudut membulat pada dua ujung atas bilah.
  final double sudutAtas;

  @override
  Path getOuterPath(Rect host, Rect? guest) {
    final path = Path();
    final r = radius + margin;
    final cx = guest?.center.dx ?? host.center.dx;

    // Titik potong busur dengan tepi atas bilah. Bila tombol diturunkan
    // sejauh `turun`, bukaan takik menyempit seperti seharusnya.
    final t = turun.clamp(0.0, r - 0.5);
    final bukaan = math.sqrt((r * r) - (t * t));

    path
      ..moveTo(host.left, host.top + sudutAtas)
      ..quadraticBezierTo(host.left, host.top, host.left + sudutAtas, host.top)
      ..lineTo(cx - bukaan, host.top)
      // Berlawanan arah jarum jam: busur melewati bagian **bawah** lingkaran,
      // jadi bilah membentuk cekungan di bawah tombol. Arah sebaliknya
      // menghasilkan tonjolan ke atas, yang terlihat seperti salah gambar.
      ..arcToPoint(
        Offset(cx + bukaan, host.top),
        radius: Radius.circular(r),
        clockwise: false,
        largeArc: true,
      )
      ..lineTo(host.right - sudutAtas, host.top)
      ..quadraticBezierTo(
        host.right,
        host.top,
        host.right,
        host.top + sudutAtas,
      )
      ..lineTo(host.right, host.bottom)
      ..lineTo(host.left, host.bottom)
      ..close();

    return path;
  }
}
