/// Постачання товару на склад.
library;

import 'traits.dart';

/// Постачання: артикул, кількість і дата, коли товар надійшов.
// Первинний конструктор не має місця для власного doc-коментаря: його
// описує коментар класу, тому лінт для нього вимкнено.
// ignore: public_member_api_docs
class const Delivery(
  /// Артикул товару, який надійшов.
  final String sku,

  /// Скільки одиниць надійшло.
  final int quantity,

  /// Дата надходження (UTC, без часу).
  @override final DateTime date,
) extends Dated with Aging implements Identifiable {
  @override
  String get id => '$sku@${date.toIso8601String().substring(0, isoDateLength)}';
}
