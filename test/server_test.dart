import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

void main() {
  final products = validateAll(
    parseAll(sampleLines).products,
    today: referenceDate,
  ).valid;
  late List<String> logs;
  late Handler handler;

  setUp(() {
    logs = [];
    handler = buildHandler(InMemoryProductStore(products), log: logs.add);
  });

  Future<Response> send(String method, String path, {Object? body}) =>
      Future.value(
        handler(
          Request(
            method,
            Uri.parse('http://localhost$path'),
            body: body is String
                ? body
                : (body == null ? '' : jsonEncode(body)),
          ),
        ),
      );

  Future<Object?> json(Response response) async =>
      jsonDecode(await response.readAsString());

  final newProduct = {
    'sku': 'ELE-7777',
    'name': 'Колонка',
    'category': 'electronics',
    'quantity': 5,
    'price': 999.0,
    'lastSupply': '2026-10-01',
  };

  group('GET /items', () {
    test('returns every product as UTF-8 JSON', () async {
      final response = await send('GET', '/items');
      expect(response.statusCode, 200);
      expect(
        response.headers['content-type'],
        'application/json; charset=utf-8',
      );
      final items = await json(response) as List<Object?>;
      expect(items, hasLength(products.length));
      expect(jsonEncode(items), contains('Бездротова миша'));
    });

    test('filters by category, lowStock and text', () async {
      final food = await json(await send('GET', '/items?category=food'));
      expect(food as List<Object?>, hasLength(4));
      final low = await json(await send('GET', '/items?lowStock=true'));
      expect(low as List<Object?>, hasLength(3));
      final text = await json(
        await send('GET', '/items?q=${Uri.encodeQueryComponent('кава')}'),
      );
      expect((text as List<Object?>).single, containsPair('sku', 'FOO-4001'));
    });

    test('sorts by price and rejects an unknown category', () async {
      final sorted = await json(await send('GET', '/items?sort=price'));
      expect(((sorted as List<Object?>).first as Map)['price'], 12.0);
      final bad = await send('GET', '/items?category=toys');
      expect(bad.statusCode, 400);
      expect(await json(bad), containsPair('error', contains('toys')));
    });
  });

  group('GET /items/<id>', () {
    test('returns one product', () async {
      final response = await send('GET', '/items/ELE-1001');
      expect(response.statusCode, 200);
      expect(await json(response), containsPair('name', 'Бездротова миша'));
    });

    test('responds 404 for a missing product and unknown route', () async {
      final missing = await send('GET', '/items/ELE-9999');
      expect(missing.statusCode, 404);
      expect(await json(missing), containsPair('error', contains('ELE-9999')));
      expect((await send('GET', '/nowhere')).statusCode, 404);
    });
  });

  group('POST /items', () {
    test('creates a product and answers 201 with Location', () async {
      final response = await send('POST', '/items', body: newProduct);
      expect(response.statusCode, 201);
      expect(response.headers['location'], '/items/ELE-7777');
      expect((await send('GET', '/items/ELE-7777')).statusCode, 200);
    });

    test('responds 400 on a malformed or invalid body', () async {
      expect(
        (await send('POST', '/items', body: 'це не JSON')).statusCode,
        400,
      );
      expect((await send('POST', '/items', body: [1, 2])).statusCode, 400);
      expect(
        (await send('POST', '/items', body: {'sku': 'x'})).statusCode,
        400,
      );
      final invalid = await send(
        'POST',
        '/items',
        body: {...newProduct, 'quantity': -3},
      );
      expect(invalid.statusCode, 400);
      expect(jsonEncode(await json(invalid)), contains('кількість'));
    });

    test('responds 409 for a duplicate sku', () async {
      final duplicate = {...newProduct, 'sku': 'ELE-1001'};
      expect((await send('POST', '/items', body: duplicate)).statusCode, 409);
    });
  });

  test('the middleware logs method, path, status and duration', () async {
    await send('GET', '/items/ELE-1001');
    await send('GET', '/items/ELE-9999');
    expect(logs, hasLength(2));
    expect(
      logs[0],
      matches(RegExp(r'^GET /items/ELE-1001 -> 200 \(\d+ мс\)$')),
    );
    expect(logs[1], contains('-> 404'));
  });
}
