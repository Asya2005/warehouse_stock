import 'dart:async';
import 'dart:isolate';

import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final products = validateAll(
    parseAll(sampleLines).products,
    today: referenceDate,
  ).valid;

  group('AsyncRepository', () {
    late AsyncRepository<Product> repository;

    setUp(() {
      repository = AsyncRepository<Product>(
        latency: Duration.zero,
        streamInterval: Duration.zero,
      );
    });

    test('save then load returns the same entity', () async {
      await repository.save(products.first);
      expect(await repository.load(products.first.id), products.first);
      expect(repository.length, 1);
    });

    test('load of a missing id completes with null', () async {
      await expectLater(repository.load('ELE-9999'), completion(isNull));
    });

    test('loadOrThrow completes with NotFoundException', () async {
      await expectLater(
        repository.loadOrThrow('ELE-9999'),
        throwsA(isA<NotFoundException>()),
      );
    });

    test('remove reports whether the entity existed', () async {
      await repository.save(products.first);
      expect(await repository.remove(products.first.id), isTrue);
      expect(await repository.remove(products.first.id), isFalse);
      expect(repository.length, 0);
    });

    test('a forgotten await leaves the repository empty', () async {
      final slow = AsyncRepository<Product>(
        latency: const Duration(milliseconds: 20),
      );
      final pending = slow.save(products.first);
      expect(slow.length, 0);
      await pending;
      expect(slow.length, 1);
    });

    test('watchAll emits entities in insertion order', () async {
      for (final product in products.take(3)) {
        await repository.save(product);
      }
      await expectLater(
        repository.watchAll().map((product) => product.id),
        emitsInOrder(<Object>[
          ...products.take(3).map((product) => product.id),
          emitsDone,
        ]),
      );
    });

    test('.wait reports partial values and all errors', () async {
      await repository.save(products.first);
      final ids = [products.first.id, 'A', 'B'];
      await expectLater(
        ids.map(repository.loadOrThrow).wait,
        throwsA(
          isA<ParallelWaitError<List<Product?>, List<AsyncError?>>>()
              .having((e) => e.values.first, 'first value', products.first)
              .having(
                (e) => e.errors.whereType<AsyncError>().length,
                'error count',
                2,
              ),
        ),
      );
    });
  });

  group('StockMonitor', () {
    test('events added before listening are not lost and keep order', () async {
      final monitor = StockMonitor()
        ..report('A', 1)
        ..report('B', 2)
        ..report('C', 3);
      unawaited(monitor.close());
      final skus = await monitor.events.map((event) => event.sku).toList();
      expect(skus, ['A', 'B', 'C']);
    });

    test('a single-subscription stream rejects a second listener', () {
      final monitor = StockMonitor();
      final subscription = monitor.events.listen((_) {});
      expect(() => monitor.events.listen((_) {}), throwsStateError);
      addTearDown(subscription.cancel);
      addTearDown(monitor.close);
    });

    test('a broadcast stream serves several listeners', () async {
      final monitor = StockMonitor(broadcast: true);
      final first = monitor.events.first;
      final second = monitor.events.first;
      monitor.report('A', 5);
      expect((await first).sku, 'A');
      expect((await second).sku, 'A');
      addTearDown(monitor.close);
    });

    test('an error in the stream surfaces with emitsError', () async {
      final monitor = StockMonitor()
        ..report('A', 1)
        ..fail(StateError('збій'));
      unawaited(monitor.close());
      await expectLater(
        monitor.events,
        emitsInOrder([isA<StockEvent>(), emitsError(isStateError), emitsDone]),
      );
    });

    test('lowStockAlerts filters, maps and stops after the limit', () async {
      final monitor = StockMonitor();
      final alerts = lowStockAlerts(monitor.events, limit: 2).toList();
      monitor
        ..report('A', 50)
        ..report('B', 4)
        ..report('C', 0)
        ..report('D', 1);
      await monitor.close();
      expect(await alerts, [
        'B: малий залишок (4 шт.)',
        'C: немає в наявності',
      ]);
    });
  });

  group('heavy computation', () {
    test('isolate result equals the synchronous result', () async {
      expect(await aggregateInIsolate(10000), aggregateGenerated(10000));
    });

    test('a global variable is not shared with an isolate', () async {
      final value = await Isolate.run(() => ++_counter);
      expect(value, 1);
      expect(_counter, 0);
    });
  });
}

int _counter = 0;
