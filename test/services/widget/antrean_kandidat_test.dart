import 'dart:convert';

import 'package:acisku/services/widget_bridge/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String daftar(List<Map<String, Object?>> entri) => jsonEncode(entri);

  test('kandidat diambil sesuai id notifikasi yang diketuk', () {
    final mentah = daftar([
      {'id': 'a', 'nominal': 1000},
      {'id': 'b', 'nominal': 2000},
    ]);

    final hasil = ambilKandidatBank(mentah, id: 'b');

    expect(hasil, isNotNull);
    expect(jsonDecode(hasil!.isi)['nominal'], 2000);
    final sisa = jsonDecode(hasil.sisa) as List;
    expect(sisa, hasLength(1));
    expect((sisa.single as Map)['id'], 'a');
  });

  test('tanpa id, kandidat paling lama yang diambil', () {
    final mentah = daftar([
      {'id': 'a', 'nominal': 1000},
      {'id': 'b', 'nominal': 2000},
    ]);

    final hasil = ambilKandidatBank(mentah);

    expect(jsonDecode(hasil!.isi)['id'], 'a');
    expect((jsonDecode(hasil.sisa) as List).single['id'], 'b');
  });

  test('id yang tidak ada tidak mengambil kandidat lain', () {
    final mentah = daftar([
      {'id': 'a', 'nominal': 1000},
    ]);

    expect(ambilKandidatBank(mentah, id: 'hilang'), isNull);
  });

  test('format lama satu objek tetap terbaca', () {
    final mentah = jsonEncode({'aplikasi': 'BRI', 'nominal': 5000});

    final hasil = ambilKandidatBank(mentah);

    expect(jsonDecode(hasil!.isi)['nominal'], 5000);
    expect(hasil.sisa, isEmpty);
    expect(ambilKandidatBank(mentah, id: 'a'), isNull);
  });

  test('JSON rusak atau antrean kosong menghasilkan null', () {
    expect(ambilKandidatBank('bukan json'), isNull);
    expect(ambilKandidatBank('[]'), isNull);
  });
}
