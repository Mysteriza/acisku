import 'dart:async';

/// Continues the last value after [pause] without any new changes.
///
/// Used for recalculation triggers: one user action changes frequently
/// multiple tables at once (wallets, transactions, categories), and any changes
/// triggers full calculation. Without delay, one save can be calculated
/// five times.
///
/// **first** values are passed immediately unless [immediateFirst] is turned off:
/// newly opened screens should not wait for a pause just because there is none
/// changes afterwards.
Stream<T> postponeChange<T>(
  Stream<T> sumber,
  Duration pause, {
  bool immediateFirst = true,
}) {
  late StreamController<T> control;
  StreamSubscription<T>? subscription;
  Timer? timer;
  T? delayed;
  var availableDelayed = false;
  var alreadyAvailableYangSent = false;

  void sendNow() {
    timer?.cancel();
    timer = null;
    if (!availableDelayed) return;
    availableDelayed = false;
    alreadyAvailableYangSent = true;
    control.add(delayed as T);
  }

  control = StreamController<T>(
    onListen: () {
      subscription = sumber.listen(
        (nilai) {
          delayed = nilai;
          availableDelayed = true;
          if (immediateFirst && !alreadyAvailableYangSent) {
            sendNow();
            return;
          }
          timer?.cancel();
          timer = Timer(pause, sendNow);
        },
        onError: control.addError,
        onDone: () {
          timer?.cancel();
          timer = null;
          // The last value is still sent so that the user does not lose anything
          // the final state is simply because the source stream has been closed.
          if (availableDelayed) {
            availableDelayed = false;
            control.add(delayed as T);
          }
          control.close();
        },
      );
    },
    onPause: () => subscription?.pause(),
    onResume: () => subscription?.resume(),
    onCancel: () {
      timer?.cancel();
      timer = null;
      return subscription?.cancel();
    },
  );

  return control.stream;
}
