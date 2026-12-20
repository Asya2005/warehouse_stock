import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';
import 'package:warehouse_stock/warehouse_stock.dart';

http.Response jsonBody(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, Object?> apiItem(int id, String title, String category) => {
  'id': id,
  'title': title,
  'category': category,
  'price': 12.5,
  'stock': 7,
  'meta': {'updatedAt': '2026-05-23T11:27:41.868Z'},
};

void main() {
  final goodBody = {
    'products': [
      apiItem(1, 'Кава', 'groceries'),
      apiItem(2, 'Помада', 'beauty'),
      apiItem(3, 'Ноутбук', 'laptops'),
    ],
  };

  group('ProductApiClient', () {
    test('maps products and skips unknown categories', () async {
      final client = MockClient((_) async => jsonBody(goodBody));
      final products = await ProductApiClient(client).fetchProducts();
      expect(products.map((product) => product.sku), ['FOO-0001', 'ELE-0003']);
      expect(products.first.lastSupply, DateTime.utc(2026, 5, 23));
    });

    test('level 1: no connection is ConnectionFailure', () async {
      final client = MockClient((_) async => throw const SocketException('x'));
      await expectLater(
        ProductApiClient(client).fetchProducts(),
        throwsA(isA<ConnectionFailure>()),
      );
      final tls = MockClient((_) async => throw const HandshakeException('z'));
      await expectLater(
        ProductApiClient(tls).fetchProducts(),
        throwsA(isA<ConnectionFailure>()),
      );
      final broken = MockClient((_) async => throw http.ClientException('y'));
      await expectLater(
        ProductApiClient(broken).fetchProducts(),
        throwsA(isA<ConnectionFailure>()),
      );
    });

    test('level 2: non-2xx status is HttpStatusFailure', () async {
      final client = MockClient((_) async => jsonBody({}, 503));
      await expectLater(
        ProductApiClient(client).fetchProducts(),
        throwsA(
          isA<HttpStatusFailure>().having((e) => e.statusCode, 'status', 503),
        ),
      );
    });

    test('level 3: broken or unexpected body is BadPayload', () async {
      final notJson = MockClient((_) async => http.Response('<html>', 200));
      await expectLater(
        ProductApiClient(notJson).fetchProducts(),
        throwsA(isA<BadPayload>()),
      );
      final wrongShape = MockClient(
        (_) async => jsonBody({'items': <Object>[]}),
      );
      await expectLater(
        ProductApiClient(wrongShape).fetchProducts(),
        throwsA(isA<BadPayload>()),
      );
    });
  });

  group('runCli', () {
    late Directory temp;
    late StringBuffer out;
    late StringBuffer err;

    Future<int> run(List<String> args, {http.Client Function()? client}) =>
        runCli(
          ['--data-dir', p.join(temp.path, 'data'), ...args],
          out: out,
          err: err,
          createClient:
              client ?? () => MockClient((_) async => jsonBody(goodBody)),
          clock: () => DateTime.utc(2026, 10, 15),
        );

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('warehouse_cli');
      out = StringBuffer();
      err = StringBuffer();
    });

    tearDown(() async {
      await temp.delete(recursive: true);
    });

    test('--help prints usage and exits with 0', () async {
      expect(await run(['--help']), exitOk);
      expect(out.toString(), contains('import'));
      expect(out.toString(), contains('--data-dir'));
    });

    test('no command and unknown option are usage errors', () async {
      expect(await run([]), exitUsage);
      expect(err.toString(), contains('Потрібна команда'));
      err.clear();
      expect(await run(['list', '--nope']), exitUsage);
      expect(err.toString(), contains('Помилка'));
    });

    test('import then list shows the imported products', () async {
      final csv = File(p.join(temp.path, 'in.csv'));
      await csv.writeAsString('${sampleLines.first}\n${sampleLines[3]}\n');
      expect(await run(['import', csv.path]), exitOk);
      expect(out.toString(), contains('Імпортовано 2 товарів'));
      out.clear();
      expect(
        await run(['list', '--sort', 'price', '--category', 'electronics']),
        exitOk,
      );
      final lines = out.toString().trim().split('\n');
      expect(lines.first, startsWith('ELE-1001'));
      expect(lines.last, contains('Усього: 2'));
    });

    test('import without a file or with a missing file fails', () async {
      expect(await run(['import']), exitUsage);
      expect(await run(['import', p.join(temp.path, 'no.csv')]), exitIo);
      expect(err.toString(), contains('Помилка файлу'));
    });

    test('fetch saves products from the API', () async {
      expect(await run(['fetch', '--limit', '5']), exitOk);
      expect(out.toString(), contains('Завантажено 2 товарів'));
      out.clear();
      await run(['list']);
      expect(out.toString(), contains('Ноутбук'));
    });

    test('network failures map to exit codes and stderr', () async {
      expect(
        await run(
          ['fetch'],
          client: () =>
              MockClient((_) async => throw const SocketException('x')),
        ),
        exitUnavailable,
      );
      expect(
        await run([
          'fetch',
        ], client: () => MockClient((_) async => jsonBody({}, 500))),
        exitProtocol,
      );
      expect(
        await run([
          'fetch',
        ], client: () => MockClient((_) async => http.Response('?', 200))),
        exitData,
      );
      expect(err.toString(), contains('Помилка API'));
      expect(await run(['fetch', '--limit', 'abc']), exitData);
    });

    test('the HTTP client is closed after use', () async {
      var closed = false;
      final client = _TrackingClient(onClose: () => closed = true);
      await run(['fetch'], client: () => client);
      expect(closed, isTrue);
    });
  });
}

class _TrackingClient extends MockClient {
  _TrackingClient({required this.onClose})
    : super((_) async => jsonBody({'products': <Object>[]}));

  final void Function() onClose;

  @override
  void close() {
    onClose();
    super.close();
  }
}
