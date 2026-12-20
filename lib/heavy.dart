/// Важке синхронне обчислення та його винесення в ізолят.
library;

import 'dart:async';
import 'dart:isolate';

/// Множник лінійного конгруентного генератора.
const _lcgMultiplier = 1103515245;

/// Приріст лінійного конгруентного генератора.
const _lcgIncrement = 12345;

/// Маска, що лишає 31 біт.
const _lcgMask = 0x7fffffff;

/// Скільки записів генерується за замовчуванням.
const defaultRecordCount = 30000000;

/// Верхня межа згенерованої кількості, шт.
const _maxQuantity = 500;

/// Кількість різних цін у генераторі.
const _priceSteps = 2000;

/// Сумарна вартість [count] згенерованих псевдовипадкових залишків.
///
/// Чисте синхронне обчислення без доступу до загального стану: його безпечно
/// виконувати в окремому ізоляті.
double aggregateGenerated(int count) {
  var seed = 42;
  var total = 0.0;
  for (var i = 0; i < count; i++) {
    seed = (seed * _lcgMultiplier + _lcgIncrement) & _lcgMask;
    final quantity = seed % _maxQuantity;
    seed = (seed * _lcgMultiplier + _lcgIncrement) & _lcgMask;
    final price = 1 + (seed % _priceSteps) / 10;
    total += quantity * price;
  }
  return total;
}

/// Те саме, що [aggregateGenerated], але в окремому ізоляті.
Future<double> aggregateInIsolate(int count) =>
    Isolate.run(() => aggregateGenerated(count));

/// Результат вимірювання: значення, тривалість і кількість «тиків» таймера,
/// що спрацювали під час роботи.
typedef Measured = ({double result, Duration elapsed, int ticks});

/// Виконує [work] і вимірює час та кількість тиків таймера з періодом [tick].
///
/// Тики показують, чи була вільна черга подій: якщо [work] блокує нитку,
/// таймер не спрацьовує.
Future<Measured> measure(
  FutureOr<double> Function() work, {
  Duration tick = const Duration(milliseconds: 10),
}) async {
  var ticks = 0;
  final timer = Timer.periodic(tick, (_) => ticks++);
  final stopwatch = Stopwatch()..start();
  final result = await work();
  stopwatch.stop();
  timer.cancel();
  return (result: result, elapsed: stopwatch.elapsed, ticks: ticks);
}
