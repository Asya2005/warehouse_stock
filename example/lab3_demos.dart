// Демонстрації до лабораторної роботи 3: кожен розділ відповідає пункту
// порядку виконання. Запуск: dart run example/lab3_demos.dart
import 'dart:async';
import 'dart:isolate';

import 'package:warehouse_stock/warehouse_stock.dart';

/// Глобальна змінна для досліду з ізолятом (пункт 15).
int globalCounter = 0;

const _shortLatency = Duration(milliseconds: 50);
const _stepLatency = Duration(milliseconds: 500);

Future<void> main() async {
  final items = validateAll(
    parseAll(sampleLines).products,
    today: referenceDate,
  ).valid;

  await forgottenAwait(items);
  await sequentialVsParallel(items);
  await errorsInGroup(items);
  await uncaughtAsyncError(items);
  await lazyGenerator(items);
  await bufferedController();
  await subscriptionWithCancel();
  await errorInTheMiddle();
  await singleVsBroadcast();
  await streamPipeline();
  await heavyComputation();
  await globalVariableInIsolate();
}

void title(String text) => print('\n=== $text');

/// Пункт 3: забутий await.
Future<void> forgottenAwait(List<Product> items) async {
  title('3. Забутий await');
  final forgotten = AsyncRepository<Product>(latency: _shortLatency);
  forgotten.save(items.first); // ignore: unawaited_futures
  print('без await: у сховищі ${forgotten.length} сутн.');

  final awaited = AsyncRepository<Product>(latency: _shortLatency);
  await awaited.save(items.first);
  print('з await:   у сховищі ${awaited.length} сутн.');
}

/// Пункт 4: послідовне й одночасне виконання.
Future<void> sequentialVsParallel(List<Product> items) async {
  title('4. Послідовно та одночасно (3 операції по 500 мс)');
  final repository = AsyncRepository<Product>(latency: _stepLatency);
  await repository.save(items[0]);
  await repository.save(items[1]);
  await repository.save(items[2]);
  final ids = items.take(3).map((product) => product.id).toList();

  final sequential = Stopwatch()..start();
  await repository.load(ids[0]);
  await repository.load(ids[1]);
  await repository.load(ids[2]);
  sequential.stop();

  final parallel = Stopwatch()..start();
  await Future.wait(ids.map(repository.load));
  parallel.stop();

  print('послідовно: ${sequential.elapsedMilliseconds} мс');
  print('одночасно:  ${parallel.elapsedMilliseconds} мс');
}

/// Пункт 5: помилка в групі операцій.
Future<void> errorsInGroup(List<Product> items) async {
  title('5. Помилка в групі: Future.wait і .wait');
  final repository = AsyncRepository<Product>(latency: _shortLatency);
  await repository.save(items[0]);
  await repository.save(items[1]);
  final ids = [items[0].id, 'MISSING-1', 'MISSING-2', items[1].id];

  try {
    await Future.wait(ids.map(repository.loadOrThrow));
  } on Object catch (error) {
    print('Future.wait кинув: $error');
    print('  тип: ${error.runtimeType}; значень немає, помилка лише перша');
  }

  try {
    await ids.map(repository.loadOrThrow).wait;
  } on ParallelWaitError<List<Product?>, List<AsyncError?>> catch (error) {
    print('.wait кинув ${error.runtimeType}');
    print('  values: ${error.values.map((item) => item?.id).toList()}');
    final messages = error.errors.map((e) => e?.error).toList();
    print('  errors: $messages');
  }
}

/// Пункт 6: неспіймана асинхронна помилка.
Future<void> uncaughtAsyncError(List<Product> items) async {
  title('6. try/catch без await не ловить помилку');
  final repository = AsyncRepository<Product>(latency: _shortLatency);
  await runZonedGuarded(() async {
    try {
      repository.loadOrThrow('MISSING'); // ignore: unawaited_futures
      print('try/catch завершився без помилки');
    } on Object catch (error) {
      print('try/catch спіймав: $error');
    }
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }, (error, stack) => print('неспіймана помилка дісталася зони: $error'));
}

/// Пункти 7 і 8: генератор async* і його лінивість.
Future<void> lazyGenerator(List<Product> items) async {
  title('7–8. Генератор async* і лінивість');
  final repository = AsyncRepository<Product>(
    latency: Duration.zero,
    streamInterval: const Duration(milliseconds: 100),
  );
  await repository.save(items[0]);
  await repository.save(items[1]);

  Stream<Product> traced() async* {
    print('  [тіло генератора почало виконуватися]');
    yield* repository.watchAll();
  }

  final stream = traced();
  print('потік створено; чекаємо 300 мс без підписки...');
  await Future<void>.delayed(const Duration(milliseconds: 300));
  print('підписуємося через await for:');
  await for (final product in stream) {
    print('  отримано ${product.id}');
  }
}

/// Пункт 9: події, додані до підписки, не губляться.
Future<void> bufferedController() async {
  title('9. Три події до підписки (потік одноразової підписки)');
  final monitor = StockMonitor()
    ..report('ELE-1001', 5)
    ..report('ELE-1002', 0)
    ..report('FOO-4001', 30);
  print('події додано, підписників ще немає');
  final received = await monitor.events.take(3).toList();
  print('отримано після підписки: $received');
  unawaited(monitor.close());
}

/// Пункт 10: listen() із явним скасуванням.
Future<void> subscriptionWithCancel() async {
  title('10. listen(): збережена підписка й cancel()');
  final monitor = StockMonitor();
  final received = <StockEvent>[];
  final StreamSubscription<StockEvent> subscription = monitor.events.listen(
    received.add,
  );
  monitor
    ..report('ELE-1001', 5)
    ..report('ELE-1002', 40);
  await Future<void>.delayed(Duration.zero);
  await subscription.cancel();
  monitor.report('ELE-1003', 1);
  await Future<void>.delayed(Duration.zero);
  print(
    'отримано до cancel: ${received.length} (подія після cancel не дійшла)',
  );
  unawaited(monitor.close());
}

/// Пункт 11: помилка всередині потоку.
Future<void> errorInTheMiddle() async {
  title('11. Помилка в середині потоку');
  Stream<int> source() {
    final controller = StreamController<int>()
      ..add(1)
      ..add(2)
      ..addError(StateError('збій у середині потоку'))
      ..add(3);
    unawaited(controller.close());
    return controller.stream;
  }

  try {
    await for (final value in source()) {
      print('await for: $value');
    }
  } on StateError catch (error) {
    print('await for перервався: $error; значення 3 не отримано');
  }

  final done = Completer<void>();
  final subscription = source().listen(
    (value) => print('listen: $value'),
    onError: (Object error) => print('listen: помилка «$error», слухаємо далі'),
    onDone: done.complete,
    cancelOnError: false,
  );
  await done.future;
  await subscription.cancel();
}

/// Пункт 12: одноразова та широкомовна підписка.
Future<void> singleVsBroadcast() async {
  title('12. Одноразовий і широкомовний потік');
  final single = StockMonitor();
  final first = single.events.listen((_) {});
  try {
    single.events.listen((_) {});
  } on StateError catch (error) {
    print('друга підписка на одноразовий потік: $error');
  }
  await first.cancel();
  unawaited(single.close());

  final broadcast = StockMonitor(broadcast: true);
  final a = <StockEvent>[];
  final b = <StockEvent>[];
  final subscriptions = [
    broadcast.events.listen(a.add),
    broadcast.events.listen(b.add),
  ];
  broadcast.report('ELE-1001', 7);
  await Future<void>.delayed(Duration.zero);
  print('широкомовний: підписник A отримав ${a.length}, B – ${b.length}');
  for (final subscription in subscriptions) {
    await subscription.cancel();
  }
  unawaited(broadcast.close());
}

/// Пункт 13: конвеєр над потоком.
Future<void> streamPipeline() async {
  title('13. Конвеєр where → map → take');
  final monitor = StockMonitor();
  Future<void> feed() async {
    for (final (sku, quantity) in [
      ('A', 50),
      ('B', 4),
      ('C', 0),
      ('D', 80),
      ('E', 2),
      ('F', 1),
    ]) {
      monitor.report(sku, quantity);
      await Future<void>.delayed(Duration.zero);
    }
    await monitor.close();
  }

  final alerts = lowStockAlerts(monitor.events).toList();
  await feed();
  print(await alerts);
}

/// Пункт 14: важке обчислення в ізоляті.
Future<void> heavyComputation() async {
  title('14. Важке обчислення: основна нитка й Isolate.run');
  const count = defaultRecordCount;
  final blocking = await measure(() => aggregateGenerated(count));
  final isolated = await measure(() => aggregateInIsolate(count));
  print('записів: $count');
  print(
    'у головній нитці: ${blocking.elapsed.inMilliseconds} мс, '
    'тиків таймера: ${blocking.ticks}',
  );
  print(
    'в Isolate.run:    ${isolated.elapsed.inMilliseconds} мс, '
    'тиків таймера: ${isolated.ticks}',
  );
  print('результати збігаються: ${blocking.result == isolated.result}');
}

/// Пункт 15: глобальна змінна в ізоляті.
Future<void> globalVariableInIsolate() async {
  title('15. Глобальна змінна всередині Isolate.run');
  final inside = await Isolate.run(() {
    globalCounter += 100;
    return globalCounter;
  });
  print('всередині ізоляту globalCounter = $inside');
  print('у головному ізоляті globalCounter = $globalCounter');
}
