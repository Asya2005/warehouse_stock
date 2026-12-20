import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final products = validateAll(
    parseAll(sampleLines).products,
    today: referenceDate,
  ).valid;
  final mouse = products.first;

  group('Product JSON', () {
    test('toJson uses stable keys and date format', () {
      expect(mouse.toJson(), {
        'sku': 'ELE-1001',
        'name': 'Бездротова миша',
        'category': 'electronics',
        'quantity': 45,
        'price': 499.9,
        'lastSupply': '2026-09-12',
      });
    });

    test('fromJson(toJson) restores an equal object', () {
      final restored = Product.fromJson(
        jsonDecode(jsonEncode(mouse.toJson())) as Map<String, Object?>,
      );
      expect(restored, mouse);
    });

    test('fromJson accepts an integer price', () {
      final json = {...mouse.toJson(), 'price': 500};
      expect(Product.fromJson(json).price, 500.0);
    });

    test('fromJson rejects wrong shapes with FormatException', () {
      final good = mouse.toJson();
      expect(
        () => Product.fromJson({...good}..remove('name')),
        throwsFormatException,
      );
      expect(
        () => Product.fromJson({...good, 'quantity': '45'}),
        throwsFormatException,
      );
      expect(
        () => Product.fromJson({...good, 'category': 'toys'}),
        throwsFormatException,
      );
      expect(
        () => Product.fromJson({...good, 'lastSupply': 'вчора'}),
        throwsFormatException,
      );
    });
  });

  group('JsonProductStore', () {
    late Directory temp;
    late JsonProductStore store;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('warehouse_stock_test');
      store = JsonProductStore(p.join(temp.path, 'nested', 'data'));
    });

    tearDown(() async {
      await temp.delete(recursive: true);
    });

    test('a missing file loads as an empty list', () async {
      expect(await store.load(), isEmpty);
    });

    test(
      'save creates the directory and load returns equal products',
      () async {
        await store.save(products);
        expect(File(store.path).existsSync(), isTrue);
        expect(await store.load(), products);
      },
    );

    test('corrupted JSON is reported as FormatException', () async {
      await Directory(store.directory).create(recursive: true);
      await File(store.path).writeAsString('{"not": "a list"}');
      await expectLater(store.load(), throwsFormatException);
      await File(store.path).writeAsString('це не JSON');
      await expectLater(store.load(), throwsFormatException);
    });

    test('mergeBySku replaces products with the same sku', () {
      final cheaper = Product.fromJson({...mouse.toJson(), 'price': 1.0});
      final merged = mergeBySku(products, [cheaper]);
      expect(merged, hasLength(products.length));
      expect(merged.first.price, 1.0);
    });
  });

  group('importCsv', () {
    test(
      'reads a file as a stream and reports bad lines with numbers',
      () async {
        final temp = await Directory.systemTemp.createTemp('warehouse_csv');
        addTearDown(() => temp.delete(recursive: true));
        final file = File(p.join(temp.path, 'in.csv'));
        await file.writeAsString(
          [
            '# коментар',
            sampleLines.first,
            '',
            'ELE-1005;Веб-камера;Електроніка;7;1250.00',
            sampleLines[1],
          ].join('\n'),
        );
        final result = await importCsv(file.path);
        expect(result.products, hasLength(2));
        expect(result.errors, ['рядок 4: очікувано 6 полів, знайдено 5']);
      },
    );

    test('a missing file throws FileSystemException', () async {
      await expectLater(
        importCsv(p.join(Directory.systemTemp.path, 'немає_такого.csv')),
        throwsA(isA<FileSystemException>()),
      );
    });
  });
}
