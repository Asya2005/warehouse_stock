import 'dart:async';

import 'package:warehouse_stock/warehouse_stock.dart';

const _latency = Duration(milliseconds: 50);

Future<void> main() async {
  final (:products, :errors) = parseAll(sampleLines);
  print(
    'Розібрано товарів: ${products.length}, пошкоджених рядків: '
    '${errors.length}',
  );
  final checked = validateAll(products, today: referenceDate);
  print('Коректних товарів: ${checked.valid.length}');

  final repository = AsyncRepository<Product>(
    latency: _latency,
    streamInterval: _latency,
  );
  final stopwatch = Stopwatch()..start();
  await checked.valid.map(repository.save).wait;
  print(
    'Збережено ${repository.length} товарів одночасно за '
    '${stopwatch.elapsedMilliseconds} мс',
  );

  print('\nПошук ELE-1001: ${(await repository.load('ELE-1001'))?.name}');
  print('Пошук ELE-9999: ${(await repository.load('ELE-9999'))?.name}');
  print('Видалено FOO-4004: ${await repository.remove('FOO-4004')}');

  print('\nПерші три товари з потоку watchAll():');
  await for (final product in repository.watchAll().take(3)) {
    print('  ${product.id}: ${product.name}');
  }

  print('\nПодії про залишки (попередження про малий залишок):');
  final monitor = StockMonitor();
  final alerts = lowStockAlerts(monitor.events, limit: 2).toList();
  monitor
    ..report('ELE-1001', 40)
    ..report('HOM-2003', 4)
    ..report('ELE-1003', 0)
    ..report('FOO-4001', 90);
  print('  ${await alerts}');
  await monitor.close();

  const count = defaultRecordCount;
  final isolated = await measure(() => aggregateInIsolate(count));
  print(
    '\nАгрегація $count записів в ізоляті: '
    '${isolated.elapsed.inMilliseconds} мс, '
    'сума ${formatMoney(isolated.result)}',
  );
}
