import 'dart:async';

import 'package:acisku/core/stream/penunda_perubahan.dart';
import 'package:flutter_test/flutter_test.dart';

/// Satu penyimpanan sering mengubah beberapa tabel, dan tiap perubahan memicu
/// perhitungan penuh. Penunda ini yang memastikan perhitungan hanya sekali.
void main() {
  /// Jeda pendek supaya uji tetap cepat; yang diuji urutannya, bukan durasinya.
  const jeda = Duration(milliseconds: 40);
  const tunggu = Duration(milliseconds: 90);

  test('nilai pertama diteruskan seketika', () async {
    final sumber = StreamController<int>();
    final diterima = <int>[];
    final langganan = tundaPerubahan(sumber.stream, jeda).listen(diterima.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(diterima, [1], reason: 'layar tidak boleh menunggu jeda');

    await sumber.close();
    await langganan.cancel();
  });

  test('rentetan perubahan hanya menghasilkan nilai terakhir', () async {
    final sumber = StreamController<int>();
    final diterima = <int>[];
    final langganan = tundaPerubahan(sumber.stream, jeda).listen(diterima.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    for (var i = 2; i <= 5; i++) {
      sumber.add(i);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(diterima, [1], reason: 'belum ada yang boleh lolos saat beruntun');

    await Future<void>.delayed(tunggu);
    expect(diterima, [1, 5], reason: 'hanya nilai terakhir yang diteruskan');

    await sumber.close();
    await langganan.cancel();
  });

  test('perubahan terpisah jauh tetap diteruskan semua', () async {
    final sumber = StreamController<int>();
    final diterima = <int>[];
    final langganan = tundaPerubahan(sumber.stream, jeda).listen(diterima.add);

    sumber.add(1);
    await Future<void>.delayed(tunggu);
    sumber.add(2);
    await Future<void>.delayed(tunggu);

    expect(diterima, [1, 2]);

    await sumber.close();
    await langganan.cancel();
  });

  test('segeraPertama dimatikan menunda nilai pertama juga', () async {
    final sumber = StreamController<int>();
    final diterima = <int>[];
    final langganan = tundaPerubahan(
      sumber.stream,
      jeda,
      segeraPertama: false,
    ).listen(diterima.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(diterima, isEmpty);

    await Future<void>.delayed(tunggu);
    expect(diterima, [1]);

    await sumber.close();
    await langganan.cancel();
  });

  test('nilai tertunda tetap dikirim saat sumber ditutup', () async {
    final sumber = StreamController<int>();
    final diterima = <int>[];
    final selesai = Completer<void>();
    final langganan = tundaPerubahan(sumber.stream, jeda).listen(
      diterima.add,
      onDone: selesai.complete,
    );

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    sumber.add(2);
    await sumber.close();
    await selesai.future;

    expect(diterima, [1, 2], reason: 'keadaan akhir tidak boleh hilang');

    await langganan.cancel();
  });

  test('galat sumber diteruskan tanpa menghentikan penundaan', () async {
    final sumber = StreamController<int>();
    final galat = <Object>[];
    final diterima = <int>[];
    final langganan = tundaPerubahan(sumber.stream, jeda).listen(
      diterima.add,
      onError: galat.add,
    );

    sumber.addError(StateError('gagal'));
    sumber.add(1);
    await Future<void>.delayed(tunggu);

    expect(galat, hasLength(1));
    expect(diterima, [1]);

    await sumber.close();
    await langganan.cancel();
  });
}
