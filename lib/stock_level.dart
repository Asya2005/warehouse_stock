/// Запечатана ієрархія станів залишку товару.
library;

/// Поріг «малого залишку» за замовчуванням, шт.
const lowStockThreshold = 10;

/// Залишок, який вважається критичним (термінове поповнення), шт.
const criticalStockThreshold = 3;

/// Цільовий запас після поповнення за замовчуванням, шт.
const targetStock = 50;

/// Стан залишку товару: немає, мало або достатньо.
///
/// Клас запечатаний: `switch` по ньому без гілки `default` перевіряється
/// компілятором на вичерпність.
sealed class StockLevel {
  /// Базовий конструктор для підтипів.
  const StockLevel();

  /// Визначає стан за кількістю [quantity] і порогом [lowThreshold].
  factory StockLevel.fromQuantity(
    int quantity, {
    int lowThreshold = lowStockThreshold,
  }) {
    if (quantity <= 0) return const OutOfStock();
    if (quantity < lowThreshold) return LowStock(quantity);
    return InStock(quantity);
  }

  /// Короткий опис стану для звіту.
  String get label;
}

/// Товару немає в наявності.
final class OutOfStock extends StockLevel {
  /// Створює стан «немає в наявності».
  const OutOfStock();

  @override
  String get label => 'немає в наявності';
}

/// Залишок малий: [quantity] одиниць.
final class LowStock extends StockLevel {
  /// Створює стан «малий залишок» на [quantity] одиниць.
  const LowStock(this.quantity);

  /// Кількість одиниць на складі.
  final int quantity;

  @override
  String get label => 'малий залишок ($quantity шт.)';
}

/// Залишок достатній: [quantity] одиниць.
final class InStock extends StockLevel {
  /// Створює стан «є в наявності» на [quantity] одиниць.
  const InStock(this.quantity);

  /// Кількість одиниць на складі.
  final int quantity;

  @override
  String get label => 'є в наявності ($quantity шт.)';
}

/// Скільки одиниць треба замовити, щоб дійти до запасу [target].
///
/// `switch`-вираз без `default`: додавання нового підтипу [StockLevel]
/// призведе до помилки компіляції тут.
int unitsToOrder(StockLevel level, {int target = targetStock}) =>
    switch (level) {
      OutOfStock() => target,
      LowStock(:final quantity) => target - quantity,
      InStock() => 0,
    };

/// Терміновість поповнення; використовує зіставлення зі зразком і охоронець
/// `when`.
String urgency(StockLevel level) => switch (level) {
  OutOfStock() => 'критично',
  LowStock(:final quantity) when quantity <= criticalStockThreshold =>
    'терміново',
  LowStock() => 'планово',
  InStock() => 'не потрібно',
};
