import 'dart:convert';

import 'package:acisku/services/widget_bridge/home_widget_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String list(List<Map<String, Object?>> entry) => jsonEncode(entry);

  test('kandidat diambil sesuai id notifikasi yang diketuk', () {
    final raw = list([
      {'id': 'a', 'nominal': 1000},
      {'id': 'b', 'nominal': 2000},
    ]);

    final results = fetchCandidateBank(raw, id: 'b');

    expect(results, isNotNull);
    expect(jsonDecode(results!.isi)['nominal'], 2000);
    final remaining = jsonDecode(results.remaining) as List;
    expect(remaining, hasLength(1));
    expect((remaining.single as Map)['id'], 'a');
  });

  test('tanpa id, kandidat paling lama yang diambil', () {
    final raw = list([
      {'id': 'a', 'nominal': 1000},
      {'id': 'b', 'nominal': 2000},
    ]);

    final results = fetchCandidateBank(raw);

    expect(jsonDecode(results!.isi)['id'], 'a');
    expect((jsonDecode(results.remaining) as List).single['id'], 'b');
  });

  test('id yang tidak ada tidak mengambil kandidat lain', () {
    final raw = list([
      {'id': 'a', 'nominal': 1000},
    ]);

    expect(fetchCandidateBank(raw, id: 'hilang'), isNull);
  });

  test('format lama satu objek tetap terbaca', () {
    final raw = jsonEncode({'aplikasi': 'BRI', 'nominal': 5000});

    final results = fetchCandidateBank(raw);

    expect(jsonDecode(results!.isi)['nominal'], 5000);
    expect(results.remaining, isEmpty);
    expect(fetchCandidateBank(raw, id: 'a'), isNull);
  });

  test('JSON rusak atau antrean kosong menghasilkan null', () {
    expect(fetchCandidateBank('bukan json'), isNull);
    expect(fetchCandidateBank('[]'), isNull);
  });
}
