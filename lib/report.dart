/// Форматування текстового звіту.
library;

import 'analytics.dart';
import 'extensions.dart';
import 'product.dart';

/// Скільки рядків потрапляє у звіт за замовчуванням.
const defaultTopCount = 5;

/// Підпис грошової суми: `1234.5` → `1234.50 грн`.
String formatMoney(double amount) => '${amount.toStringAsFixed(2)} грн';

/// Формує текстовий звіт про найдорожчі (або найдешевші) товари зі [items].
///
/// У звіт потрапляє не більше [topCount] товарів, відсортованих за ціною:
/// від найдорожчого, а за [ascending] — від найдешевшого. Поля рядка
/// з’єднуються через [separator]. Вік постачання рахується станом на [today].
/// За [maskArticles] артикули частково приховуються.
String buildReport(
  List<Product> items, {
  required DateTime today,
  int topCount = defaultTopCount,
  bool ascending = false,
  String separator = ' | ',
  bool maskArticles = false,
}) {
  final nextNumber = makeCounter();
  final buffer = StringBuffer('Топ-$topCount за ціною')
    ..writeln(ascending ? ' (від найдешевшого):' : ' (від найдорожчого):');
  final top = sortByPrice(items, ascending: ascending).take(topCount);
  for (final product in top) {
    final fields = [
      maskArticles ? product.sku.withMaskedSkus : product.sku,
      product.name,
      '${product.quantity} шт.',
      formatMoney(product.price),
      'постачання ${product.ageInDays(today: today)} дн. тому',
    ];
    buffer.writeln('${nextNumber()}. ${fields.join(separator)}');
  }
  return buffer.toString().trimRight();
}
