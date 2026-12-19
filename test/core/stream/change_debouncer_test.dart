import 'dart:async';

import 'package:acisku/core/stream/change_debouncer.dart';
import 'package:flutter_test/flutter_test.dart';

/// One store frequently changes multiple tables, and each change triggers
/// full calculation. This delay ensures the calculation only once.
void main() {
  /// Short pauses to keep testing fast; what is tested is the sequence, not the duration.
  const pause = Duration(milliseconds: 40);
  const wait = Duration(milliseconds: 90);

  test('nilai pertama diteruskan seketika', () async {
    final sumber = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      sumber.stream,
      pause,
    ).listen(received.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(received, [1], reason: 'layar tidak boleh menunggu jeda');

    await sumber.close();
    await subscription.cancel();
  });

  test('rentetan perubahan hanya menghasilkan nilai terakhir', () async {
    final sumber = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      sumber.stream,
      pause,
    ).listen(received.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    for (var i = 2; i <= 5; i++) {
      sumber.add(i);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(received, [1], reason: 'belum ada yang boleh lolos saat beruntun');

    await Future<void>.delayed(wait);
    expect(received, [1, 5], reason: 'hanya nilai terakhir yang diteruskan');

    await sumber.close();
    await subscription.cancel();
  });

  test('perubahan terpisah jauh tetap diteruskan semua', () async {
    final sumber = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      sumber.stream,
      pause,
    ).listen(received.add);

    sumber.add(1);
    await Future<void>.delayed(wait);
    sumber.add(2);
    await Future<void>.delayed(wait);

    expect(received, [1, 2]);

    await sumber.close();
    await subscription.cancel();
  });

  test('segeraPertama dimatikan menunda nilai pertama juga', () async {
    final sumber = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      sumber.stream,
      pause,
      immediateFirst: false,
    ).listen(received.add);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(received, isEmpty);

    await Future<void>.delayed(wait);
    expect(received, [1]);

    await sumber.close();
    await subscription.cancel();
  });

  test('nilai tertunda tetap dikirim saat sumber ditutup', () async {
    final sumber = StreamController<int>();
    final received = <int>[];
    final done = Completer<void>();
    final subscription = postponeChange(
      sumber.stream,
      pause,
    ).listen(received.add, onDone: done.complete);

    sumber.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    sumber.add(2);
    await sumber.close();
    await done.future;

    expect(received, [1, 2], reason: 'keadaan akhir tidak boleh hilang');

    await subscription.cancel();
  });

  test('galat sumber diteruskan tanpa menghentikan penundaan', () async {
    final sumber = StreamController<int>();
    final error = <Object>[];
    final received = <int>[];
    final subscription = postponeChange(
      sumber.stream,
      pause,
    ).listen(received.add, onError: error.add);

    sumber.addError(StateError('gagal'));
    sumber.add(1);
    await Future<void>.delayed(wait);

    expect(error, hasLength(1));
    expect(received, [1]);

    await sumber.close();
    await subscription.cancel();
  });
}
