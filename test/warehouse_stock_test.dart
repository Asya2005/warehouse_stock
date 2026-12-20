import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final today = DateTime.utc(2026, 10, 15);
  final parsed = parseAll(sampleLines);
  final checked = validateAll(parsed.products, today: today);

  test('parseLine reports each kind of corrupted data', () {
    expect(parseLine('A;B;C;1;2.0').error, contains('полів'));
    expect(parseLine('A;B;C;x;2.0;2026-01-01').error, contains('кількість'));
    expect(parseLine('A;B;C;1;x;2026-01-01').error, contains('ціна'));
    expect(parseLine('A;B;C;1;2.0;2026-13-45').error, contains('дата'));
    expect(parseLine('A;B;C;1;2.0;2026-01-01').product?.quantity, 1);
  });

  test('sample data has 3 broken lines and 2 invalid products', () {
    expect(parsed.errors, hasLength(3));
    expect(parsed.products, hasLength(17));
    expect(checked.violations, hasLength(2));
    expect(checked.valid, hasLength(15));
  });

  test('aggregation pipelines', () {
    expect(lowStock(checked.valid), hasLength(3));
    expect(totalValue(checked.valid), closeTo(168845.5, 0.01));
    expect(priceRange(checked.valid), (min: 12.0, max: 1899.0));
    expect(priceRange([]), isNull);
    expect(groupByCategory(checked.valid).keys, hasLength(4));
  });

  test('sorting direction is switchable', () {
    final asc = sortByPrice(checked.valid);
    final desc = sortByPrice(checked.valid, ascending: false);
    expect(asc.first.price, 12.0);
    expect(desc.first.price, 1899.0);
  });

  test('closures capture their variables', () {
    final next = makeCounter();
    expect([next(), next(), next()], [1, 2, 3]);
    expect(makeCounter()(), 1);
    expect(checked.valid.where(inCategory('Продукти')), hasLength(4));
  });

  test('regular expression and masking', () {
    expect(isValidSku('ELE-1001'), isTrue);
    expect(isValidSku('bad-sku'), isFalse);
    expect(maskSkus('ELE-1001 і FOO-4002'), 'ELE-**01 і FOO-**02');
  });

  test('dates', () {
    final mouse = findBySku(checked.valid, 'ELE-1001');
    if (mouse == null) fail('ELE-1001 має бути у складі');
    expect(ageInDays(mouse, today: today), 33);
    expect(findBySku(checked.valid, 'ELE-9999'), isNull);
  });
}
