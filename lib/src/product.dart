/// Незмінний клас товару складу та розбір його з рядків.
library;

import 'category.dart';
import 'stock_level.dart';
import 'traits.dart';

/// Розділювач полів у вхідному рядку.
const fieldSeparator = ';';

/// Кількість полів у коректному рядку.
const fieldCount = 6;

/// Результат розбору рядка: або [Product], або текст помилки.
///
/// Рівно одне з полів дорівнює `null`.
typedef ParseResult = ({Product? product, String? error});

/// Товар складу: артикул, назва, категорія, кількість, ціна й дата
/// останнього постачання.
///
/// Клас незмінний: усі поля `final`. Порівнюється за значенням.
class Product extends Dated with Aging implements Identifiable {
  /// Створює товар із готових значень без перевірки діапазонів.
  ///
  /// Конструктор оголошено `const`, проте викликати його як константний
  /// можна лише з константною датою; [DateTime] константою не буває.
  const Product({
    required this.sku,
    required this.name,
    required this.category,
    required this.quantity,
    required this.price,
    required this.lastSupply,
  });

  /// Розбирає рядок «артикул;назва;категорія;кількість;ціна;дата».
  ///
  /// Кидає [FormatException] з описом проблеми, якщо рядок пошкоджений.
  /// Для масової обробки зручніший [Product.tryParse].
  Product.fromCsv(String line) : this._fromCells(_checkedCells(line));

  /// Те саме, що [Product.fromCsv], але повторний розбір того самого рядка
  /// повертає вже створений екземпляр.
  factory Product.fromCsvCached(String line) =>
      _cache.putIfAbsent(line, () => Product.fromCsv(line));

  Product._fromCells(List<String> cells)
    : sku = cells[0],
      name = cells[1],
      category = Category.values.firstWhere(
        (category) => category.title == cells[2],
      ),
      quantity = int.parse(cells[3]),
      price = double.parse(cells[4]),
      lastSupply = _utcDate(DateTime.parse(cells[5]));

  static final Map<String, Product> _cache = {};

  /// Розбирає рядок без винятків: повертає товар або опис помилки.
  static ParseResult tryParse(String line) {
    final cells = _split(line);
    final problem = _problem(cells);
    return problem == null
        ? (product: Product._fromCells(cells), error: null)
        : (product: null, error: problem);
  }

  /// Артикул у форматі `XXX-0000`.
  final String sku;

  /// Назва товару.
  final String name;

  /// Категорія товару.
  final Category category;

  /// Кількість одиниць на складі.
  final int quantity;

  /// Ціна однієї одиниці, грн.
  final double price;

  /// Дата останнього постачання (UTC, без часу).
  final DateTime lastSupply;

  @override
  String get id => sku;

  @override
  DateTime get date => lastSupply;

  /// Вартість залишку цього товару, грн.
  double get value => quantity * price;

  /// Стан залишку: немає, мало або достатньо.
  StockLevel get level => StockLevel.fromQuantity(quantity);

  @override
  bool operator ==(Object other) =>
      other is Product &&
      other.sku == sku &&
      other.name == name &&
      other.category == category &&
      other.quantity == quantity &&
      other.price == price &&
      other.lastSupply == lastSupply;

  @override
  int get hashCode =>
      Object.hash(sku, name, category, quantity, price, lastSupply);

  @override
  String toString() => 'Product($sku, $name, $quantity шт., $price грн)';

  /// Створює товар із JSON-мапи, одержаної з `jsonDecode`.
  ///
  /// Кожне поле перевіряється за типом шаблоном: приведення `as` кидало б
  /// [TypeError] на неправильному типі, а шаблон дозволяє повідомити про
  /// проблему як [FormatException]. Кидає [FormatException], якщо бракує
  /// поля, його тип неправильний, категорія невідома або дата некоректна.
  factory Product.fromJson(Map<String, Object?> json) {
    if (json case {
      'sku': final String sku,
      'name': final String name,
      'category': final String categoryName,
      'quantity': final int quantity,
      'price': final num price,
      'lastSupply': final String dateText,
    }) {
      final category = Category.values
          .where((category) => category.name == categoryName)
          .firstOrNull;
      final date = DateTime.tryParse(dateText);
      if (category == null) {
        throw FormatException('невідома категорія «$categoryName»', json);
      }
      if (date == null) {
        throw FormatException('дата «$dateText» некоректна', json);
      }
      return Product(
        sku: sku,
        name: name,
        category: category,
        quantity: quantity,
        price: price.toDouble(),
        lastSupply: _utcDate(date),
      );
    }
    throw FormatException('некоректний JSON товару', json);
  }

  /// Перетворює товар на мапу, придатну для `jsonEncode`.
  ///
  /// Категорія записується іменем перелічення, дата – як `РРРР-ММ-ДД`.
  Map<String, Object?> toJson() => {
    'sku': sku,
    'name': name,
    'category': category.name,
    'quantity': quantity,
    'price': price,
    'lastSupply': lastSupply.toIso8601String().substring(0, isoDateLength),
  };

  static List<String> _split(String line) =>
      line.split(fieldSeparator).map((field) => field.trim()).toList();

  static List<String> _checkedCells(String line) {
    final cells = _split(line);
    final problem = _problem(cells);
    if (problem != null) throw FormatException(problem, line);
    return cells;
  }

  static DateTime _utcDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// Опис першої знайденої проблеми або `null`, якщо поля коректні.
  static String? _problem(List<String> cells) {
    if (cells.length != fieldCount) {
      return 'очікувано $fieldCount полів, знайдено ${cells.length}';
    }
    final [sku, name, categoryTitle, quantityText, priceText, dateText] = cells;
    if (sku.isEmpty || name.isEmpty) return 'порожнє обов’язкове поле';
    if (Category.fromTitle(categoryTitle) == null) {
      return 'невідома категорія «$categoryTitle»';
    }
    if (int.tryParse(quantityText) == null) {
      return 'кількість «$quantityText» не є цілим числом';
    }
    if (double.tryParse(priceText) == null) {
      return 'ціна «$priceText» не є числом';
    }
    final date = DateTime.tryParse(dateText);
    // tryParse не відхиляє неіснуючі дати: «2026-13-45» стає 2027-02-14.
    // Тому розібрану дату форматують назад і порівнюють із вхідним текстом.
    if (date == null ||
        date.toIso8601String().substring(0, isoDateLength) != dateText) {
      return 'дата «$dateText» некоректна';
    }
    return null;
  }
}

/// Розбирає всі рядки [lines].
///
/// Повертає товари з коректних рядків і перелік повідомлень про помилки
/// з номерами пошкоджених рядків (нумерація з одиниці).
({List<Product> products, List<String> errors}) parseAll(
  Iterable<String> lines,
) {
  final results = lines.map(Product.tryParse).toList();
  return (
    products: results.map((result) => result.product).nonNulls.toList(),
    errors: results.indexed
        .where((entry) => entry.$2.error != null)
        .map((entry) => 'рядок ${entry.$1 + 1}: ${entry.$2.error}')
        .toList(),
  );
}
