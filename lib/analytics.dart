/// Конвеєри обробки, групування, сортування й замикання над товарами.
library;

import 'product.dart';

/// Поріг «малого залишку» за замовчуванням, шт.
const lowStockThreshold = 10;

/// Скільки днів без постачання вважається застарілим залишком.
const staleAfterDays = 90;

/// Умова відбору товарів.
typedef Predicate = bool Function(Product product);

/// Діапазон цін: найменша й найбільша.
typedef PriceRange = ({double min, double max});

/// Створює лічильник, який за кожного виклику повертає наступне число
/// починаючи з одиниці.
///
/// Замикання захоплює змінну `count` із зовнішньої функції: вона живе, доки
/// живе повернена функція, і не доступна нікому, крім неї.
int Function() makeCounter() {
  var count = 0;
  return () => ++count;
}

/// Створює предикат «товар належить категорії [category]».
///
/// Замикання захоплює параметр [category].
Predicate inCategory(String category) =>
    (product) => product.category == category;

/// Створює предикат «залишок менший за [limit]».
///
/// Замикання захоплює параметр [limit].
Predicate stockBelow(int limit) =>
    (product) => product.quantity < limit;

/// Фільтрація: товари, яких лишилося менше за [threshold].
List<Product> lowStock(
  List<Product> items, {
  int threshold = lowStockThreshold,
}) => items.where(stockBelow(threshold)).toList();

/// Перетворення: підписи «назва (артикул)» для кожного товару.
List<String> displayNames(List<Product> items) =>
    items.map((product) => '${product.name} (${product.sku})').toList();

/// Згортка: загальна вартість залишків, грн.
double totalValue(List<Product> items) =>
    items.fold(0.0, (sum, product) => sum + product.quantity * product.price);

/// Згортка: середня ціна одиниці; для порожнього списку — `0`.
double averagePrice(List<Product> items) => items.isEmpty
    ? 0
    : items.fold(0.0, (sum, product) => sum + product.price) / items.length;

/// Згортка: найменша й найбільша ціна, або `null` для порожнього списку.
PriceRange? priceRange(List<Product> items) {
  final first = items.firstOrNull;
  if (first == null) return null;
  return items.skip(1).fold<PriceRange>(
    (min: first.price, max: first.price),
    (range, product) => (
      min: product.price < range.min ? product.price : range.min,
      max: product.price > range.max ? product.price : range.max,
    ),
  );
}

/// Групує [items] за категорією, зберігаючи порядок першої появи.
Map<String, List<Product>> groupByCategory(List<Product> items) => items.fold(
  <String, List<Product>>{},
  (groups, product) =>
      groups..putIfAbsent(product.category, () => []).add(product),
);

/// Вартість залишків для кожної групи з [groups].
Map<String, double> valueByCategory(Map<String, List<Product>> groups) =>
    groups.map((category, items) => MapEntry(category, totalValue(items)));

/// Копія [items], відсортована за ціною; за [ascending] — від меншої до більшої.
List<Product> sortByPrice(List<Product> items, {bool ascending = true}) =>
    _sorted(items, (a, b) => a.price.compareTo(b.price), ascending: ascending);

/// Копія [items], відсортована за кількістю на складі.
List<Product> sortByQuantity(List<Product> items, {bool ascending = true}) =>
    _sorted(
      items,
      (a, b) => a.quantity.compareTo(b.quantity),
      ascending: ascending,
    );

List<Product> _sorted(
  List<Product> items,
  Comparator<Product> compare, {
  required bool ascending,
}) {
  final result = [...items]..sort(compare);
  return ascending ? result : result.reversed.toList();
}

/// Вік останнього постачання [product] у цілих днях станом на [today].
int ageInDays(Product product, {required DateTime today}) =>
    today.difference(product.lastSupply).inDays;

/// Товари, які не постачали довше за [maxAge] станом на [today].
List<Product> staleProducts(
  List<Product> items, {
  required DateTime today,
  Duration maxAge = const Duration(days: staleAfterDays),
}) => items
    .where((product) => today.difference(product.lastSupply) > maxAge)
    .toList();

/// Товар з артикулом [sku] або `null`, якщо такого немає.
Product? findBySku(List<Product> items, String sku) =>
    items.where((product) => product.sku == sku).firstOrNull;

/// Перший товар категорії [category] або [fallback], якщо категорія порожня.
Product firstInCategory(
  List<Product> items,
  String category, {
  required Product fallback,
}) => items.firstWhere(inCategory(category), orElse: () => fallback);
