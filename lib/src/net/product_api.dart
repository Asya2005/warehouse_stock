/// HTTP-клієнт зовнішнього REST API з каталогом товарів.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../category.dart';
import '../product.dart';

/// Базова адреса відкритого API, що не потребує ключа.
final defaultApiBase = Uri.parse('https://dummyjson.com/');

/// Скільки чекати відповіді сервера.
const requestTimeout = Duration(seconds: 15);

/// Найбільший номер товару, який вміщується в артикул `XXX-0000`.
const _maxApiId = 9999;

/// Відповідність категорій API категоріям складу. Інші категорії пропускаються.
const apiCategories = <String, Category>{
  'groceries': Category.food,
  'laptops': Category.electronics,
  'smartphones': Category.electronics,
  'tablets': Category.electronics,
  'mobile-accessories': Category.electronics,
  'furniture': Category.home,
  'home-decoration': Category.home,
  'kitchen-accessories': Category.home,
};

/// Помилка взаємодії із зовнішнім API.
///
/// Запечатаний клас: кожен із трьох рівнів відмов має власний підтип.
sealed class ApiException implements Exception {
  /// Створює помилку з описом [message].
  const ApiException(this.message);

  /// Опис проблеми для користувача.
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// З’єднання з сервером не встановлено (немає мережі, тайм-аут, помилка DNS).
final class ConnectionFailure extends ApiException {
  /// Створює помилку з’єднання.
  const ConnectionFailure(super.message);
}

/// Сервер відповів кодом, відмінним від 2xx.
final class HttpStatusFailure extends ApiException {
  /// Створює помилку для коду відповіді [statusCode].
  const HttpStatusFailure(this.statusCode)
    : super('сервер відповів кодом $statusCode');

  /// Код відповіді HTTP.
  final int statusCode;
}

/// Тіло відповіді не вдалося розібрати або воно має неочікувану форму.
final class BadPayload extends ApiException {
  /// Створює помилку некоректної відповіді.
  const BadPayload(super.message);
}

/// Клієнт API товарів.
///
/// Клієнт [http.Client] передається ззовні, тому в тестах його замінюють
/// на `MockClient`; закриває його той, хто створив.
class ProductApiClient {
  /// Створює клієнт поверх [client]; за [baseUri] за замовчуванням
  /// використовується [defaultApiBase].
  ProductApiClient(this._client, {Uri? baseUri})
    : baseUri = baseUri ?? defaultApiBase;

  final http.Client _client;

  /// Базова адреса API.
  final Uri baseUri;

  /// Завантажує до [limit] товарів і перетворює їх на товари складу.
  ///
  /// Товари з невідомою категорією пропускаються. Кидає підтипи
  /// [ApiException]: [ConnectionFailure], [HttpStatusFailure], [BadPayload].
  Future<List<Product>> fetchProducts({int limit = 30}) async {
    final uri = baseUri
        .resolve('products')
        .replace(queryParameters: {'limit': '$limit'});
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(requestTimeout);
    } on IOException catch (error) {
      // SocketException, HandshakeException (помилка TLS), HttpException.
      throw ConnectionFailure('немає з’єднання: $error');
    } on http.ClientException catch (error) {
      throw ConnectionFailure('помилка клієнта: ${error.message}');
    } on TimeoutException {
      throw const ConnectionFailure('сервер не відповів вчасно');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpStatusFailure(response.statusCode);
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException catch (error) {
      throw BadPayload('тіло відповіді не є коректним JSON: ${error.message}');
    }
    if (decoded case {'products': final List<Object?> items}) {
      return items.map(_toProduct).nonNulls.toList();
    }
    throw const BadPayload('у відповіді немає масиву products');
  }

  /// Перетворює елемент відповіді на товар або `null`, якщо його слід
  /// пропустити.
  Product? _toProduct(Object? item) {
    if (item case {
      'id': final int id,
      'title': final String title,
      'category': final String slug,
      'price': final num price,
      'stock': final int stock,
      'meta': {'updatedAt': final String updatedAt},
    }) {
      final category = apiCategories[slug];
      final date = DateTime.tryParse(updatedAt);
      if (category == null || date == null || id < 1 || id > _maxApiId) {
        return null;
      }
      return Product(
        sku: '${category.skuPrefix}-${id.toString().padLeft(4, '0')}',
        name: title,
        category: category,
        quantity: stock,
        price: price.toDouble(),
        lastSupply: DateTime.utc(date.year, date.month, date.day),
      );
    }
    return null;
  }
}
