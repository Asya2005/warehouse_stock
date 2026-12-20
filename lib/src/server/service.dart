/// HTTP-сервіс складських залишків на основі shelf.
library;

import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import '../analytics.dart';
import '../category.dart';
import '../product.dart';
import '../stock_level.dart';
import '../storage/json_store.dart';
import '../validation.dart';

/// Заголовок `content-type` для відповідей сервісу.
const jsonContentType = 'application/json; charset=utf-8';

/// Товар із таким артикулом уже є.
class DuplicateSkuException implements Exception {
  /// Створює виняток для артикула [sku].
  const DuplicateSkuException(this.sku);

  /// Артикул, який уже існує.
  final String sku;

  @override
  String toString() => 'DuplicateSkuException: товар $sku уже існує';
}

/// Сховище товарів, яке використовує сервіс.
abstract interface class ProductStore {
  /// Усі товари.
  Future<List<Product>> loadAll();

  /// Товар з артикулом [sku] або `null`.
  Future<Product?> findBySku(String sku);

  /// Додає [product]; кидає [DuplicateSkuException], якщо артикул зайнятий.
  Future<void> add(Product product);
}

/// Сховище в пам’яті.
class InMemoryProductStore implements ProductStore {
  /// Створює сховище з початковими товарами [initial].
  InMemoryProductStore([Iterable<Product> initial = const []])
    : _items = [...initial];

  final List<Product> _items;

  @override
  Future<List<Product>> loadAll() async => [..._items];

  @override
  Future<Product?> findBySku(String sku) async =>
      _items.where((product) => product.sku == sku).firstOrNull;

  @override
  Future<void> add(Product product) async {
    if (await findBySku(product.sku) != null) {
      throw DuplicateSkuException(product.sku);
    }
    _items.add(product);
  }
}

/// Сховище, яке зберігає зміни у файлі JSON, спільному з консольним
/// застосунком.
class FileProductStore implements ProductStore {
  /// Створює сховище поверх файлового сховища [file].
  const FileProductStore(this.file);

  /// Файлове сховище.
  final JsonProductStore file;

  @override
  Future<List<Product>> loadAll() => file.load();

  @override
  Future<Product?> findBySku(String sku) async =>
      (await file.load()).where((product) => product.sku == sku).firstOrNull;

  @override
  Future<void> add(Product product) async {
    final items = await file.load();
    if (items.any((existing) => existing.sku == product.sku)) {
      throw DuplicateSkuException(product.sku);
    }
    await file.save([...items, product]);
  }
}

/// Відповідь JSON із кодом [status] і правильним `content-type`.
Response jsonResponse(
  Object? body, {
  int status = 200,
  Map<String, String> headers = const {},
}) => Response(
  status,
  body: jsonEncode(body),
  headers: {'content-type': jsonContentType, ...headers},
);

/// Відповідь про помилку у вигляді `{"error": "..."}`.
Response errorResponse(int status, String message, {List<String>? details}) =>
    jsonResponse({'error': message, 'details': ?details}, status: status);

/// Будує маршрутизатор: `GET /items`, `GET /items/<id>`, `POST /items`.
///
/// `GET /items` приймає параметри запиту `category` (ім’я категорії),
/// `lowStock=true`, `q` (підрядок назви) і `sort` (`sku`, `price`,
/// `quantity`).
Router buildRouter(ProductStore store) {
  final router = Router(
    notFoundHandler: (request) => errorResponse(404, 'маршрут не знайдено'),
  );

  router.get('/items', (Request request) async {
    final query = request.url.queryParameters;
    var items = await store.loadAll();
    final categoryName = query['category'];
    if (categoryName != null) {
      final names = Category.values.map((category) => category.name).toList();
      if (!names.contains(categoryName)) {
        return errorResponse(
          400,
          'невідома категорія «$categoryName»',
          details: ['доступні: ${names.join(', ')}'],
        );
      }
      items = items.where((p) => p.category.name == categoryName).toList();
    }
    if (query['lowStock'] == 'true') {
      items = lowStock(items, threshold: lowStockThreshold);
    }
    final text = query['q'];
    if (text != null && text.isNotEmpty) {
      final needle = text.toLowerCase();
      items = items
          .where((p) => p.name.toLowerCase().contains(needle))
          .toList();
    }
    items = switch (query['sort']) {
      'price' => sortByPrice(items),
      'quantity' => sortByQuantity(items),
      _ => items,
    };
    return jsonResponse(items.map((product) => product.toJson()).toList());
  });

  router.get('/items/<id>', (Request request, String id) async {
    final product = await store.findBySku(id);
    if (product == null) return errorResponse(404, 'товар $id не знайдено');
    return jsonResponse(product.toJson());
  });

  router.post('/items', (Request request) async {
    final Object? decoded;
    try {
      decoded = jsonDecode(await request.readAsString());
    } on FormatException catch (error) {
      return errorResponse(
        400,
        'тіло запиту не є коректним JSON',
        details: [error.message],
      );
    }
    if (decoded is! Map<String, Object?>) {
      return errorResponse(400, 'очікувався JSON-об’єкт');
    }
    final Product product;
    try {
      product = Product.fromJson(decoded);
    } on FormatException catch (error) {
      return errorResponse(400, 'некоректний товар', details: [error.message]);
    }
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final violations = validateProduct(product, today: today);
    if (violations.isNotEmpty) {
      return errorResponse(
        400,
        'товар не пройшов перевірку',
        details: violations,
      );
    }
    try {
      await store.add(product);
    } on DuplicateSkuException catch (error) {
      return errorResponse(409, 'товар ${error.sku} уже існує');
    }
    return jsonResponse(
      product.toJson(),
      status: 201,
      headers: {'location': '/items/${product.sku}'},
    );
  });

  return router;
}

/// Проміжний обробник, що журналює кожен запит: метод, шлях, код відповіді
/// і тривалість у мілісекундах.
Middleware requestLogger(void Function(String line) log) =>
    (Handler inner) => (Request request) async {
      final stopwatch = Stopwatch()..start();
      try {
        final response = await inner(request);
        log(
          '${request.method} /${request.url} -> ${response.statusCode} '
          '(${stopwatch.elapsedMilliseconds} мс)',
        );
        return response;
      } on Object {
        log(
          '${request.method} /${request.url} -> виняток '
          '(${stopwatch.elapsedMilliseconds} мс)',
        );
        rethrow;
      }
    };

/// Повний обробник сервісу: журналювання плюс маршрути.
Handler buildHandler(
  ProductStore store, {
  required void Function(String line) log,
}) => const Pipeline()
    .addMiddleware(requestLogger(log))
    .addHandler(buildRouter(store).call);
