/// Методи розширення для рядків і колекцій товарів.
library;

import 'category.dart';
import 'product.dart';

/// Формат артикула: три великі латинські літери, дефіс і чотири цифри.
final skuPattern = RegExp(r'^(?<prefix>[A-Z]{3})-(?<number>\d{4})$');

/// Артикул для маскування: цифри ділять на приховані й видимі.
final _skuMaskPattern = RegExp(
  r'(?<prefix>[A-Z]{3})-(?<hidden>\d{2})(?<visible>\d{2})',
);

/// Робота з артикулами в рядках.
extension SkuText on String {
  /// Чи відповідає рядок формату артикула `XXX-0000`.
  bool get isValidSku => skuPattern.hasMatch(this);

  /// Рядок, у якому перші дві цифри кожного артикула замінено зірочками:
  /// `ELE-1001` перетворюється на `ELE-**01`.
  String get withMaskedSkus => replaceAllMapped(_skuMaskPattern, (match) {
    // RegExp.replaceAllMapped завжди передає RegExpMatch, а лише він має
    // namedGroup; тому приведення типу безпечне.
    final named = match as RegExpMatch;
    return '${named.namedGroup('prefix')}-**${named.namedGroup('visible')}';
  });
}

/// Підсумки за колекцією товарів.
extension ProductCollection on Iterable<Product> {
  /// Загальна вартість залишків, грн.
  double get totalValue => fold(0.0, (sum, product) => sum + product.value);

  /// Кількість товарів і їхня сумарна вартість одним записом.
  ({int count, double value}) get summary => (count: length, value: totalValue);

  /// Групує товари за категорією, зберігаючи порядок першої появи.
  Map<Category, List<Product>> groupByCategory() => fold(
    <Category, List<Product>>{},
    (groups, product) =>
        groups..putIfAbsent(product.category, () => []).add(product),
  );
}
