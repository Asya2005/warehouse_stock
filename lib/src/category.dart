/// Категорії товарів складу.
library;

/// Категорія товару з префіксом артикула й українською назвою.
enum Category {
  /// Електроніка, артикули `ELE-…`.
  electronics('ELE', 'Електроніка'),

  /// Побутова техніка, артикули `HOM-…`.
  home('HOM', 'Побутова техніка'),

  /// Канцелярія, артикули `STA-…`.
  stationery('STA', 'Канцелярія'),

  /// Продукти, артикули `FOO-…`.
  food('FOO', 'Продукти');

  const Category(this.skuPrefix, this.title);

  /// Три літери, з яких починаються артикули цієї категорії.
  final String skuPrefix;

  /// Назва категорії у вхідних даних і звітах.
  final String title;

  /// Категорія з назвою [title] або `null`, якщо такої немає.
  static Category? fromTitle(String title) =>
      values.where((category) => category.title == title).firstOrNull;

  /// Чи починається [sku] з префікса цієї категорії.
  bool ownsSku(String sku) => sku.startsWith('$skuPrefix-');

  @override
  String toString() => title;
}
