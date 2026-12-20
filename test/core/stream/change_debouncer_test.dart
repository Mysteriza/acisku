import 'dart:async';

import 'package:acisku/core/stream/change_debouncer.dart';
import 'package:flutter_test/flutter_test.dart';

/// One store frequently changes multiple tables, and each change triggers
/// full calculation. This delay ensures the calculation only once.
void main() {
  /// Short pauses to keep testing fast; what is tested is the sequence, not the duration.
  const pause = Duration(milliseconds: 40);
  const wait = Duration(milliseconds: 90);

  test('value pertama diteruskan seketika', () async {
    final source = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      source.stream,
      pause,
    ).listen(received.add);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(received, [1], reason: 'layar tidak boleh menunggu jeda');

    await source.close();
    await subscription.cancel();
  });

  test('rentetan perubahan hanya menghasilkan value terakhir', () async {
    final source = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      source.stream,
      pause,
    ).listen(received.add);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    for (var i = 2; i <= 5; i++) {
      source.add(i);
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    expect(received, [1], reason: 'belum ada yang boleh lolos saat beruntun');

    await Future<void>.delayed(wait);
    expect(received, [1, 5], reason: 'hanya value terakhir yang diteruskan');

    await source.close();
    await subscription.cancel();
  });

  test('perubahan terpisah jauh tetap diteruskan semua', () async {
    final source = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      source.stream,
      pause,
    ).listen(received.add);

    source.add(1);
    await Future<void>.delayed(wait);
    source.add(2);
    await Future<void>.delayed(wait);

    expect(received, [1, 2]);

    await source.close();
    await subscription.cancel();
  });

  test('segeraPertama dimatikan menunda value pertama juga', () async {
    final source = StreamController<int>();
    final received = <int>[];
    final subscription = postponeChange(
      source.stream,
      pause,
      immediateFirst: false,
    ).listen(received.add);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    expect(received, isEmpty);

    await Future<void>.delayed(wait);
    expect(received, [1]);

    await source.close();
    await subscription.cancel();
  });

  test('value tertunda tetap dikirim saat source ditutup', () async {
    final source = StreamController<int>();
    final received = <int>[];
    final done = Completer<void>();
    final subscription = postponeChange(
      source.stream,
      pause,
    ).listen(received.add, onDone: done.complete);

    source.add(1);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    source.add(2);
    await source.close();
    await done.future;

    expect(received, [1, 2], reason: 'keadaan akhir tidak boleh hilang');

    await subscription.cancel();
  });

  test('galat source diteruskan tanpa menghentikan penundaan', () async {
    final source = StreamController<int>();
    final error = <Object>[];
    final received = <int>[];
    final subscription = postponeChange(
      source.stream,
      pause,
    ).listen(received.add, onError: error.add);

    source.addError(StateError('gagal'));
    source.add(1);
    await Future<void>.delayed(wait);

    expect(error, hasLength(1));
    expect(received, [1]);

    await source.close();
    await subscription.cancel();
  });
}
