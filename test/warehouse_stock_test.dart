import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

/// Клас із перевизначеним `==`, але без `hashCode`: показує, чому
/// перевизначати треба обидва.
class _NoHashKey {
  _NoHashKey(this.id);

  final int id;

  @override
  // ignore: hash_and_equals
  bool operator ==(Object other) => other is _NoHashKey && other.id == id;
}

void main() {
  final today = DateTime.utc(2026, 10, 15);
  final parsed = parseAll(sampleLines);
  final checked = validateAll(parsed.products, today: today);
  const mouseLine = 'ELE-1001;Бездротова миша;Електроніка;45;499.90;2026-09-12';

  group('Category', () {
    test('has members and lookup', () {
      expect(Category.fromTitle('Продукти'), Category.food);
      expect(Category.fromTitle('Невідома'), isNull);
      expect(Category.electronics.ownsSku('ELE-1001'), isTrue);
      expect(Category.electronics.ownsSku('FOO-1001'), isFalse);
    });
  });

  group('Product', () {
    test('fromCsv parses a valid line', () {
      final product = Product.fromCsv(mouseLine);
      expect(product.category, Category.electronics);
      expect(product.quantity, 45);
      expect(product.lastSupply, DateTime.utc(2026, 9, 12));
      expect(product.id, 'ELE-1001');
    });

    test('fromCsv throws FormatException on corrupted lines', () {
      expect(() => Product.fromCsv('A;B;C;1;2.0'), throwsFormatException);
      expect(
        () => Product.fromCsv('A;B;Продукти;x;2.0;2026-01-01'),
        throwsFormatException,
      );
      expect(
        () => Product.fromCsv('A;B;Продукти;1;2.0;2026-13-45'),
        throwsFormatException,
      );
      expect(
        () => Product.fromCsv('A;B;Невідома;1;2.0;2026-01-01'),
        throwsFormatException,
      );
    });

    test('tryParse reports problems without exceptions', () {
      expect(Product.tryParse('A;B;C').error, contains('полів'));
      expect(Product.tryParse(mouseLine).product?.name, 'Бездротова миша');
    });

    test('factory returns the cached instance', () {
      expect(
        identical(
          Product.fromCsvCached(mouseLine),
          Product.fromCsvCached(mouseLine),
        ),
        isTrue,
      );
      expect(
        identical(Product.fromCsv(mouseLine), Product.fromCsv(mouseLine)),
        isFalse,
      );
    });

    test('== and hashCode make equal objects one Set element', () {
      final set = {Product.fromCsv(mouseLine), Product.fromCsv(mouseLine)};
      expect(set, hasLength(1));
    });

    test('== without hashCode breaks hash collections', () {
      final set = {_NoHashKey(1), _NoHashKey(1)};
      expect(_NoHashKey(1) == _NoHashKey(1), isTrue);
      expect(set, hasLength(2));
    });
  });

  group('StockLevel', () {
    test('factory picks subtype by quantity', () {
      expect(StockLevel.fromQuantity(0), isA<OutOfStock>());
      expect(StockLevel.fromQuantity(9), isA<LowStock>());
      expect(StockLevel.fromQuantity(10), isA<InStock>());
    });

    test('switch expression and guard', () {
      expect(unitsToOrder(const OutOfStock()), 50);
      expect(unitsToOrder(const LowStock(4)), 46);
      expect(unitsToOrder(const InStock(80)), 0);
      expect(urgency(const OutOfStock()), 'критично');
      expect(urgency(const LowStock(3)), 'терміново');
      expect(urgency(const LowStock(5)), 'планово');
      expect(urgency(const InStock(20)), 'не потрібно');
    });
  });

  group('mixin Aging', () {
    test('works for two unrelated classes', () {
      final product = Product.fromCsv(mouseLine);
      final delivery = Delivery('ELE-1001', 5, DateTime.utc(2026, 10, 1));
      expect(product.ageInDays(today: today), 33);
      expect(delivery.ageInDays(today: today), 14);
      expect(product.isStale(today: today), isFalse);
      expect(
        product.isStale(today: today, maxAge: const Duration(days: 10)),
        isTrue,
      );
    });
  });

  group('Repository', () {
    test('stores Identifiable entities', () {
      final repository = Repository<Product>()..addAll(checked.valid);
      expect(repository.length, 15);
      expect(repository.findById('ELE-1001')?.name, 'Бездротова миша');
      expect(repository.findById('ELE-9999'), isNull);
      expect(repository.where((p) => p.quantity == 0), hasLength(1));
      final deliveries = Repository<Delivery>()
        ..add(Delivery('A', 1, DateTime.utc(2026)));
      expect(deliveries.length, 1);
    });
  });

  group('extensions and records', () {
    test('String extension', () {
      expect('ELE-1001'.isValidSku, isTrue);
      expect('bad-sku'.isValidSku, isFalse);
      expect('ELE-1001 і FOO-4002'.withMaskedSkus, 'ELE-**01 і FOO-**02');
    });

    test('collection extension and record destructuring', () {
      final (:count, :value) = checked.valid.summary;
      expect(count, 15);
      expect(value, closeTo(168845.5, 0.01));
      expect(checked.valid.groupByCategory().keys, hasLength(4));
    });
  });

  group('pipeline', () {
    test('sample data', () {
      expect(parsed.errors, hasLength(3));
      expect(parsed.products, hasLength(17));
      expect(checked.violations, hasLength(2));
    });

    test('analytics', () {
      expect(lowStock(checked.valid), hasLength(3));
      expect(priceRange(checked.valid), (min: 12.0, max: 1899.0));
      expect(priceRange([]), isNull);
      expect(sortByPrice(checked.valid).first.price, 12.0);
      expect(sortByPrice(checked.valid, ascending: false).first.price, 1899.0);
      expect(staleProducts(checked.valid, today: today), hasLength(4));
      final next = makeCounter();
      expect([next(), next()], [1, 2]);
    });

    test('report', () {
      final report = buildReport(checked.valid, today: today, topCount: 2);
      expect(report, contains('1. ELE-1002'));
      expect(report.split('\n'), hasLength(3));
    });
  });
}
