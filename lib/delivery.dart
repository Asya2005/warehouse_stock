/// Постачання товару на склад.
library;

import 'traits.dart';

/// Постачання: артикул, кількість і дата, коли товар надійшов.
class Delivery extends Dated with Aging implements Identifiable {
  /// Створює постачання товару [sku] у кількості [quantity] від [date].
  const Delivery(this.sku, this.quantity, this.date);

  /// Артикул товару, який надійшов.
  final String sku;

  /// Скільки одиниць надійшло.
  final int quantity;

  @override
  final DateTime date;

  @override
  String get id => '$sku@${date.toIso8601String().substring(0, isoDateLength)}';
}
