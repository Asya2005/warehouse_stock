import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final parsed = parseAll(sampleLines);
  print('Розібрано товарів: ${parsed.products.length}');
  print('Пошкоджені рядки (${parsed.errors.length}):');
  parsed.errors.map((error) => '  $error').forEach(print);

  final checked = validateAll(parsed.products, today: referenceDate);
  print('\nПорушення діапазонів (${checked.violations.length}):');
  checked.violations.map((violation) => '  $violation').forEach(print);

  final items = checked.valid;
  print('\nДо обробки передано коректних товарів: ${items.length}');

  print('\nМалий залишок (менше $lowStockThreshold шт.):');
  displayNames(lowStock(items)).map((name) => '  $name').forEach(print);

  print('\nЗагальна вартість залишків: ${formatMoney(totalValue(items))}');
  print('Середня ціна: ${formatMoney(averagePrice(items))}');
  final range = priceRange(items);
  if (range != null) {
    print('Ціни: від ${formatMoney(range.min)} до ${formatMoney(range.max)}');
  }

  print('\nВартість за категоріями:');
  valueByCategory(groupByCategory(items)).forEach((category, value) {
    print('  $category: ${formatMoney(value)}');
  });

  final stale = staleProducts(items, today: referenceDate);
  print('\nНе постачали понад $staleAfterDays днів: ${stale.length}');
  displayNames(stale).map((name) => '  $name').forEach(print);

  final mouse = findBySku(items, 'ELE-1001');
  print('\nПошук ELE-1001: ${mouse?.name ?? 'не знайдено'}');
  print(
    'Пошук ELE-9999: ${findBySku(items, 'ELE-9999')?.name ?? 'не знайдено'}',
  );

  print('\n${buildReport(items, today: referenceDate, maskArticles: true)}');
  print(
    '\n${buildReport(items, today: referenceDate, topCount: 3, ascending: true, separator: '; ')}',
  );

  print('\nНайбільші залишки:');
  sortByQuantity(items, ascending: false)
      .take(3)
      .map((product) => '  ${product.name}: ${product.quantity} шт.')
      .forEach(print);
}
