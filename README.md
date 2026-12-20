# warehouse_stock

Наскрізний проєкт з дисципліни «Програмування мовою Dart»: складські залишки
крамниці (варіант 5). Предметну область обрано самостійно, бо номер у списку
збірної групи авторці невідомий.

Кожна лабораторна робота має окремий стан у Git:

| Робота | Де |
|---|---|
| ЛР 1 – функції й колекції, без класів | тег `lab1` |
| ЛР 2 – об’єктно-орієнтована модель | гілка `lab2` (цей README) |

## Запуск

```powershell
dart pub get
dart run bin/warehouse_stock.dart
dart test
dart analyze
dart format .
dart fix --dry-run
```

Якщо шлях до проєкту містить нелатинські літери, `dart run` без імені файлу й
`dart test` можуть завершитися помилкою «package_config.json did not contain
its own root package». Тоді проєкт слід перенести в каталог із латинським
шляхом.

## Що змінилося порівняно з ЛР 1

| ЛР 1 (функції й записи) | ЛР 2 (класи) |
|---|---|
| `Product` – `typedef` на запис | `Product` – незмінний клас з `==`, `hashCode`, `toString` |
| `parseLine` – функція | `Product.fromCsv` (кидає `FormatException`) і `Product.tryParse` (без винятків) |
| категорія – `String` | `enum Category` з полями, конструктором і методами |
| стан залишку не моделювався | `sealed class StockLevel` із трьома підтипами |
| `isValidSku`, `maskSkus` – функції | методи розширення на `String` |
| вік рахувала функція `ageInDays` | домішка `Aging on Dated` |
| `List<Product>` скрізь | `Repository<T extends Identifiable>` |

## Структура

| Файл | Зміст |
|---|---|
| `lib/category.dart` | `enum Category` |
| `lib/traits.dart` | `Identifiable`, `Dated`, домішка `Aging`, `AuditNote` |
| `lib/stock_level.dart` | запечатана ієрархія `StockLevel`, `unitsToOrder`, `urgency` |
| `lib/product.dart` | клас `Product`, `parseAll` |
| `lib/delivery.dart` | `Delivery` на первинному конструкторі |
| `lib/repository.dart` | `Repository<T extends Identifiable>` |
| `lib/extensions.dart` | розширення `SkuText` і `ProductCollection` |
| `lib/validation.dart`, `lib/analytics.dart`, `lib/report.dart` | функції ЛР 1, що тепер працюють з об’єктами |
| `lib/sample_data.dart` | вхідні рядки (ті самі, що в ЛР 1) |
| `bin/warehouse_stock.dart` | точка входу |
| `test/` | 16 модульних тестів |

## Проєктні рішення

**`Product` незмінний.** Усі поля `final`, конструктор генеративний і
`const`. Викликати його як константний із `DateTime` не можна (дата не буває
константою), тому `const` тут лише відображає незмінність. Значення не
перевіряються в конструкторі: перевірку діапазонів виконує `validateProduct`,
як і в ЛР 1, щоб некоректні дані можна було прочитати й показати.

**Два способи розбору.** `Product.fromCsv` – іменований конструктор,
що замінив `parseLine`; на пошкоджений рядок він кидає `FormatException`.
`Product.tryParse` повертає запис `({Product? product, String? error})` і
не кидає нічого – його використовує `parseAll`, щоб не ловити очікувану
помилку винятком. Обидва спираються на одну функцію `_problem`.

**Фабричний конструктор `Product.fromCsvCached`** повертає вже створений
екземпляр для повторного рядка. Фабрика, а не звичайний конструктор, тому що
конструктор завжди створює новий об’єкт, а фабрика може повернути наявний.

**`==` і `hashCode` – разом.** Якщо перевизначити лише `==`, два однакові
товари потрапляють у `Set` двома елементами, бо множина спершу порівнює хеші
(див. тест `== without hashCode breaks hash collections`).

**`sealed class StockLevel`.** Підтипи: `OutOfStock`, `LowStock`, `InStock`.
`switch`-вираз у `unitsToOrder` і `urgency` не має `default`, тож додавання
четвертого підтипу ламає компіляцію саме там, де його не врахували.
Експеримент і текст помилки – у `docs/exhaustiveness_error.txt`. Альтернатива
– абстрактний клас: тоді компілятор не перевіряє вичерпність.

**Домішка `Aging on Dated`.** Вік потрібен `Product` і `Delivery`, але не
`AuditNote`, хоча всі три мають дату. Якщо покласти `ageInDays` в `Dated`,
вік отримають і ті, кому він не потрібен. Окремий проміжний клас
(`AgedDated`) закрив би клас-предок і заважав би успадковувати щось інше,
бо в Dart одне успадкування. Обмеження `on Dated` дає домішці доступ до
`date` і забороняє підмішувати її до класів без дати.

**Метод розширення.** `SkuText` на `String` і `ProductCollection` на
`Iterable<Product>` додають предметні методи до вбудованих типів, не
створюючи обгорток.

**`Repository<T extends Identifiable>`.** Обмеження параметра типу дає змогу
читати `item.id` всередині сховища й не дозволяє поставити туди тип без
ідентифікатора (`Repository<String>` не скомпілюється). Те саме сховище
працює для `Product` і `Delivery`.

**`enum Category`** має поля (`skuPrefix`, `title`), конструктор і методи
(`fromTitle`, `ownsSku`). Тепер артикул перевіряється на відповідність
категорії.

**Записи й зіставлення зі зразком.** `ProductCollection.summary` повертає
запис `({int count, double value})`, який `bin/` розбирає деструктуризацією.
`urgency` використовує зразок з охоронцем
`LowStock(:final quantity) when quantity <= 3`.

**Первинний конструктор.** `Delivery` написано двічі: класично (коміт
`670164f`) і на первинному конструкторі Dart 3.13 (поточна версія). Код без
коментарів: 11 рядків проти 10 – різниця невелика, бо більшу частину займають
типи й `extends`/`with`/`implements`; користь у тому, що поле й параметр
конструктора оголошуються один раз. Поведінка не змінилася.

## Залежності

Залежностей часу виконання немає. Dev-залежності: `lints` (набір правил
`recommended`, офіційний від команди Dart; альтернативи `flutter_lints`,
`very_good_analysis`) і `test` (запуск `dart test`; альтернатива – власні
`assert`).

## Вживання `!`, `late`, `dynamic`

- Оператор `!` – не використовується.
- Ключове слово `late` – не використовується.
- Тип `dynamic` – не використовується; ввімкнено `strict-casts`,
  `strict-inference`, `strict-raw-types`.
- Приведення `match as RegExpMatch` у `SkuText.withMaskedSkus`:
  `replaceAllMapped` оголошує параметр як `Match`, а `namedGroup` є лише в
  `RegExpMatch`, який `RegExp` завжди й передає.
- `Category.values.firstWhere(...)` у `Product._fromCells` без `orElse`:
  категорію вже перевірено в `_problem`, тож елемент гарантовано існує.
- Директива `// ignore: public_member_api_docs` у `delivery.dart`: у
  первинного конструктора немає місця для власного doc-коментаря, його
  описує коментар класу. Директива `// ignore: hash_and_equals` лише в
  тесті, який навмисно показує помилку.

## Результати перевірок

Виводи команд збережено в `docs/`: `lab2_analyze_output.txt`,
`lab2_test_output.txt`, `lab2_fix_dry_run.txt` (`Nothing to fix!`),
`lab2_run_output.txt`.
