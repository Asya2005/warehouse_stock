/// Конвеєри, сортування й замикання над об’єктами товарів.
library;

import 'category.dart';
import 'product.dart';
import 'stock_level.dart';

/// Умова відбору товарів.
typedef Predicate = bool Function(Product product);

/// Діапазон цін: найменша й найбільша.
typedef PriceRange = ({double min, double max});

/// Створює лічильник, який за кожного виклику повертає наступне число
/// починаючи з одиниці.
///
/// Замикання захоплює змінну `count` із зовнішньої функції.
int Function() makeCounter() {
  var count = 0;
  return () => ++count;
}

/// Створює предикат «товар належить категорії [category]».
Predicate inCategory(Category category) =>
    (product) => product.category == category;

/// Створює предикат «залишок менший за [limit]».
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

/// Вартість залишків для кожної групи з [groups].
Map<Category, double> valueByCategory(Map<Category, List<Product>> groups) =>
    groups.map(
      (category, items) => MapEntry(
        category,
        items.fold(0.0, (sum, product) => sum + product.value),
      ),
    );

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

/// Товари, які не постачали довше за [maxAge] станом на [today].
List<Product> staleProducts(
  List<Product> items, {
  required DateTime today,
  Duration maxAge = const Duration(days: 90),
}) => items
    .where((product) => product.isStale(today: today, maxAge: maxAge))
    .toList();
