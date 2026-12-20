import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final (:products, :errors) = parseAll(sampleLines);
  print('Розібрано товарів: ${products.length}');
  print('Пошкоджені рядки (${errors.length}):');
  errors.map((error) => '  $error').forEach(print);

  final checked = validateAll(products, today: referenceDate);
  print('\nПорушення (${checked.violations.length}):');
  checked.violations.map((violation) => '  $violation').forEach(print);

  final repository = Repository<Product>()..addAll(checked.valid);
  final items = repository.all;
  final (:count, :value) = items.summary;
  print(
    '\nУ сховищі товарів: $count, вартість залишків: ${formatMoney(value)}',
  );
  print('Пошук ELE-1001: ${repository.findById('ELE-1001')?.name}');
  print('Пошук ELE-9999: ${repository.findById('ELE-9999')?.name}');

  print('\nСтани залишку та поповнення (ціль $targetStock шт.):');
  for (final product in items.where((p) => p.level is! InStock)) {
    final level = product.level;
    print(
      '  ${product.name}: ${level.label}; ${urgency(level)}, '
      'замовити ${unitsToOrder(level)}',
    );
  }

  print('\nВартість за категоріями:');
  valueByCategory(items.groupByCategory()).forEach((category, value) {
    print('  $category: ${formatMoney(value)}');
  });

  final stale = staleProducts(items, today: referenceDate);
  print('\nНе постачали понад 90 днів: ${stale.length}');
  displayNames(stale).map((name) => '  $name').forEach(print);

  final delivery = Delivery('ELE-1001', 20, DateTime.utc(2026, 10, 1));
  print(
    '\nПостачання ${delivery.id}: вік '
    '${delivery.ageInDays(today: referenceDate)} дн.',
  );

  final first = Product.fromCsv(sampleLines.first);
  final same = Product.fromCsv(sampleLines.first);
  print(
    '\nОднакові товари: == ${first == same}, у Set: '
    '${{first, same}.length}, кеш: '
    '${identical(Product.fromCsvCached(sampleLines.first), Product.fromCsvCached(sampleLines.first))}',
  );

  print('\n${buildReport(items, today: referenceDate, maskArticles: true)}');
}
