/// Перевірка діапазонів значень розібраних товарів.
library;

import 'extensions.dart';
import 'product.dart';

/// Найменша допустима кількість товару на складі.
const minQuantity = 0;

/// Найбільша допустима кількість товару на складі.
const maxQuantity = 100000;

/// Найменша допустима ціна, грн.
const minPrice = 0.01;

/// Найбільша допустима ціна, грн.
const maxPrice = 1000000.0;

/// Найраніший допустимий рік постачання.
const earliestSupplyYear = 2000;

/// Перелік порушень для товару [product] станом на [today].
///
/// Порожній список означає, що товар коректний.
List<String> validateProduct(Product product, {required DateTime today}) => [
  if (!product.sku.isValidSku)
    'артикул «${product.sku}» не відповідає формату XXX-0000'
  else if (!product.category.ownsSku(product.sku))
    'артикул «${product.sku}» не відповідає категорії «${product.category}»',
  if (product.quantity < minQuantity || product.quantity > maxQuantity)
    'кількість ${product.quantity} поза діапазоном $minQuantity–$maxQuantity',
  if (product.price < minPrice || product.price > maxPrice)
    'ціна ${product.price} поза діапазоном $minPrice–$maxPrice',
  if (product.lastSupply.isAfter(today)) 'дата постачання в майбутньому',
  if (product.lastSupply.year < earliestSupplyYear)
    'рік постачання раніший за $earliestSupplyYear',
];

/// Ділить [products] на коректні й некоректні станом на [today].
///
/// Для некоректних товарів повертає повідомлення про порушення,
/// кожне з артикулом на початку.
({List<Product> valid, List<String> violations}) validateAll(
  List<Product> products, {
  required DateTime today,
}) => (
  valid: products
      .where((product) => validateProduct(product, today: today).isEmpty)
      .toList(),
  violations: products
      .expand(
        (product) => validateProduct(
          product,
          today: today,
        ).map((violation) => '${product.sku}: $violation'),
      )
      .toList(),
);
