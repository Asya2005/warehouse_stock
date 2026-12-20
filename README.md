# warehouse_stock

Наскрізний проєкт з дисципліни «Програмування мовою Dart»: складські залишки
крамниці (варіант 5). Предметну область обрано самостійно, бо номер у списку
збірної групи авторці невідомий.

| Робота | Де |
|---|---|
| ЛР 1 – функції й колекції, без класів | тег `lab1` |
| ЛР 2 – об’єктно-орієнтована модель | гілка `lab2` |
| ЛР 3 – асинхронність (цей README) | гілка `lab3` |

## Запуск

```powershell
dart pub get
dart run bin/warehouse_stock.dart
dart run example/lab3_demos.dart
dart test
dart analyze
dart format .
dart fix --dry-run
```

Якщо шлях до проєкту містить нелатинські літери, `dart run` без імені файлу й
`dart test` можуть завершитися помилкою «package_config.json did not contain
its own root package». Тоді проєкт слід перенести в каталог із латинським
шляхом.

## Що додано в ЛР 3

| Файл | Зміст |
|---|---|
| `lib/async_repository.dart` | `AsyncRepository<T extends Identifiable>`: `load`, `loadOrThrow`, `save`, `remove`, `watchAll` (`async*`), `NotFoundException` |
| `lib/stock_monitor.dart` | `StockEvent`, `StockMonitor` на `StreamController`, конвеєр `lowStockAlerts` |
| `lib/heavy.dart` | важке обчислення `aggregateGenerated`, `aggregateInIsolate` (`Isolate.run`), `measure` |
| `example/lab3_demos.dart` | по одній демонстрації на пункти 3–15 завдання |
| `test/async_test.dart` | 14 асинхронних тестів (разом з ЛР 2 – 30) |
| `docs/lab3_*.txt` | виводи команд, текст помилок лінтів |

## Проєктні рішення

**Затримка – параметр сховища.** Імітацію джерела даних (`Future.delayed`)
задає параметр `latency`. У демонстраціях він 50–500 мс, у тестах нульовий, тож
тести виконуються миттєво. Альтернатива – пакет `fake_async`; його не
підключено, бо нульова затримка дає той самий ефект без залежності.

**Окремий `AsyncRepository`, а не `async`-версія `Repository`.** Синхронне
сховище з ЛР 2 лишилося як є: його методи не мають бути `Future`. Спільний
інтерфейс не вводився, бо сигнатури різні (повернення `T?` проти `Future<T?>`).

**`NotFoundException` і `loadOrThrow`.** `load` повертає `null` для відсутньої
сутності, а `loadOrThrow` кидає виняток: так є і «м’який», і «жорсткий»
варіант, а групові помилки (пункт 5) мають що демонструвати.

**`watchAll` бере знімок значень.** Генератор `async*` призупиняється на
кожному `await`, і за цей час сховище може змінитися. Обхід по знімку
`[..._items.values]` не дає отримати `ConcurrentModificationError`.

**Потік подій.** `StockMonitor` за замовчуванням створює потік одноразової
підписки: події, додані до першого слухача, буферизуються і не губляться.
Параметр `broadcast` дає широкомовний потік, але той не буферизує.

**Правило підписок.** Кожен `listen()` зберігає `StreamSubscription` і має
явне `cancel()` (у демонстраціях і тестах – безпосередньо або через
`addTearDown`). Контролери закриваються через `close()`.

**Ізолят лише для важкого обчислення.** Агрегація 30 млн згенерованих записів
у головній нитці займає близько 650 мс і повністю блокує чергу подій; в
`Isolate.run` – стільки само, але таймер працює. Тому ізолят виправданий не
швидкістю, а вільною чергою подій. Для легких обчислень запуск ізоляту
коштував би дорожче, ніж сама робота.

**Лінти.** `unawaited_futures` і `discarded_futures` увімкнено в
`analysis_options.yaml`. У демонстраціях два місця свідомо пропускають `await`
(`// ignore: unawaited_futures`): це і є досліджуване явище. Без `ignore` лінт
підсвічує їх, див. `docs/lab3_lint_findings.txt`.

## Залежності

Залежностей часу виконання немає: використано лише `dart:async` і
`dart:isolate`. Dev-залежності: `lints` (набір `recommended`; альтернативи
`flutter_lints`, `very_good_analysis`) і `test` (запуск `dart test`;
альтернатива – власні `assert`).

## Вживання `!`, `late`, `dynamic`

- Оператор `!` – не використовується.
- Тип `dynamic` – не використовується; ввімкнено `strict-casts`,
  `strict-inference`, `strict-raw-types`.
- Ключове слово `late` – **лише в `test/async_test.dart`**: змінна
  `repository` оголошена як `late AsyncRepository<Product>` і ініціалізується в
  `setUp` перед кожним тестом. Альтернатива – `AsyncRepository<Product>?` з
  оператором `!` – гірша; у коді бібліотеки `late` немає.
- Приведення `match as RegExpMatch` у `SkuText.withMaskedSkus` і `firstWhere`
  без `orElse` у `Product._fromCells` – як і в ЛР 2: `RegExp` завжди
  передає `RegExpMatch`, а категорію вже перевірено в `_problem`.
- `// ignore: public_member_api_docs` у `delivery.dart` – первинний конструктор
  не можна документувати окремо (ЛР 2).

## Результати перевірок

`docs/lab3_analyze_output.txt` – без зауважень; `docs/lab3_fix_dry_run.txt` –
`Nothing to fix!`; `docs/lab3_test_output.txt` – усі 30 тестів пройшли;
`docs/lab3_run_output.txt`, `docs/lab3_demos_output.txt` – вивід програм.
