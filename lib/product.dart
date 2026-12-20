/// Розбір одного рядка вхідних даних у запис товару.
library;

/// Розділювач полів у вхідному рядку.
const fieldSeparator = ';';

/// Кількість полів у коректному рядку.
const fieldCount = 6;

/// Довжина дати у форматі `РРРР-ММ-ДД`.
const isoDateLength = 10;

/// Товар складу: артикул, назва, категорія, кількість, ціна й дата
/// останнього постачання (UTC, без часу).
typedef Product = ({
  String sku,
  String name,
  String category,
  int quantity,
  double price,
  DateTime lastSupply,
});

/// Результат розбору рядка: або [Product], або текст помилки.
///
/// Рівно одне з полів дорівнює `null`.
typedef ParseResult = ({Product? product, String? error});

/// Формат артикула: три великі латинські літери, дефіс і чотири цифри.
final skuPattern = RegExp(r'^(?<prefix>[A-Z]{3})-(?<number>\d{4})$');

/// Частини артикула для маскування: цифри ділять на приховані й видимі.
final _skuMaskPattern = RegExp(
  r'(?<prefix>[A-Z]{3})-(?<hidden>\d{2})(?<visible>\d{2})',
);

/// Чи відповідає [sku] формату `XXX-0000`.
bool isValidSku(String sku) => skuPattern.hasMatch(sku);

/// Замінює у [text] перші дві цифри кожного артикула на зірочки:
/// `ELE-1001` перетворюється на `ELE-**01`.
String maskSkus(String text) => text.replaceAllMapped(_skuMaskPattern, (match) {
  // RegExp.replaceAllMapped завжди передає RegExpMatch, а лише він має
  // namedGroup; тому приведення типу безпечне.
  final named = match as RegExpMatch;
  return '${named.namedGroup('prefix')}-**${named.namedGroup('visible')}';
});

/// Розбирає рядок [line] у товар.
///
/// Не кидає винятків на очікуваних помилках: замість цього повертає
/// [ParseResult] із описом проблеми (бракує поля, нечислове значення,
/// некоректна дата).
ParseResult parseLine(String line) {
  final fields = line
      .split(fieldSeparator)
      .map((field) => field.trim())
      .toList();
  if (fields.length != fieldCount) {
    return (
      product: null,
      error: 'очікувано $fieldCount полів, знайдено ${fields.length}',
    );
  }
  final [sku, name, category, quantityText, priceText, dateText] = fields;
  if (sku.isEmpty || name.isEmpty || category.isEmpty) {
    return (product: null, error: 'порожнє обов’язкове поле');
  }
  final quantity = int.tryParse(quantityText);
  if (quantity == null) {
    return (
      product: null,
      error: 'кількість «$quantityText» не є цілим числом',
    );
  }
  final price = double.tryParse(priceText);
  if (price == null) {
    return (product: null, error: 'ціна «$priceText» не є числом');
  }
  final date = DateTime.tryParse(dateText);
  // tryParse не відхиляє неіснуючі дати: «2026-13-45» стає 2027-02-14.
  // Тому розібрану дату форматують назад і порівнюють із вхідним текстом.
  if (date == null ||
      date.toIso8601String().substring(0, isoDateLength) != dateText) {
    return (product: null, error: 'дата «$dateText» некоректна');
  }
  return (
    product: (
      sku: sku,
      name: name,
      category: category,
      quantity: quantity,
      price: price,
      lastSupply: DateTime.utc(date.year, date.month, date.day),
    ),
    error: null,
  );
}

/// Розбирає всі рядки [lines].
///
/// Повертає товари з коректних рядків і перелік повідомлень про помилки
/// з номерами пошкоджених рядків (нумерація з одиниці).
({List<Product> products, List<String> errors}) parseAll(
  Iterable<String> lines,
) {
  final results = lines.map(parseLine).toList();
  return (
    products: results.map((result) => result.product).nonNulls.toList(),
    errors: results.indexed
        .where((entry) => entry.$2.error != null)
        .map((entry) => 'рядок ${entry.$1 + 1}: ${entry.$2.error}')
        .toList(),
  );
}
