# warehouse_stock

Складські залишки крамниці (варіант 5 наскрізного проєкту з дисципліни
«Програмування мовою Dart»; предметну область обрано самостійно, бо номер у
списку збірної групи авторці невідомий).

Пакет містить:

- **консольний застосунок** `bin/warehouse_stock.dart`: імпорт товарів із CSV,
  збереження у файл JSON, перегляд зі фільтрами, завантаження даних із
  зовнішнього REST API;
- **HTTP-сервіс** `bin/server.dart` на `shelf` і `shelf_router`, який віддає й
  приймає ті самі дані.

Попередні лабораторні роботи: ЛР 1 – тег `lab1`, ЛР 2 – гілка `lab2`,
ЛР 3 – гілка `lab3`, ЛР 4 – гілка `lab4` (цей README).

## Запуск

```powershell
dart pub get
dart run bin/warehouse_stock.dart --help
dart run bin/warehouse_stock.dart import data/sample.csv
dart run bin/warehouse_stock.dart list --low-stock
dart run bin/warehouse_stock.dart list --category food --sort price
dart run bin/warehouse_stock.dart fetch --limit 30
dart run bin/server.dart --port 8080
```

Якщо шлях до проєкту містить нелатинські літери, `dart run` без імені файлу й
`dart test` можуть завершитися помилкою «package_config.json did not contain
its own root package». Тоді проєкт слід перенести в каталог із латинським
шляхом. Із `dart run bin/…` та `dart analyze` проблеми немає.

### Команди та опції

| Команда / опція | Що робить |
|---|---|
| `import <файл.csv>` | потоково читає CSV, перевіряє товари, зливає їх за артикулом у `products.json` |
| `list` | виводить збережені товари; опції `--category`, `--sort sku\|price\|quantity`, `--low-stock` |
| `fetch` | завантажує товари з REST API; опції `--limit`, `--base-url` |
| `--data-dir`, `-d` | каталог із `products.json` (типово `data`) |
| `--help`, `-h` | довідка |

Помилки йдуть у `stderr`, код завершення задає `exitCode`:

| Код | Значення | Типовий виняток |
|---|---|---|
| 0 | успіх | – |
| 64 | неправильне використання | `FormatException` від `args`, неправильний `--limit` |
| 65 | пошкоджені дані | `FormatException` (JSON у файлі, тіло відповіді) |
| 69 | мережа недоступна | `SocketException`, `HandshakeException`, `ClientException`, тайм-аут |
| 74 | помилка файлу | `FileSystemException` |
| 76 | відповідь сервера не 2xx | код стану перевіряється явно |

### HTTP-сервіс

| Маршрут | Відповідь |
|---|---|
| `GET /items` | масив товарів; параметри `category`, `lowStock=true`, `q`, `sort=price\|quantity` |
| `GET /items/<артикул>` | товар або `404` |
| `POST /items` | `201` із `Location`; `400` на некоректне тіло чи невалідний товар; `409` на дубль |

Усі відповіді мають `content-type: application/json; charset=utf-8`. Кожен
запит журналює `requestLogger`. Приклади запитів і відповідей –
`docs/lab4_server_session.txt`.

## Структура

```text
bin/warehouse_stock.dart   лише точка входу CLI
bin/server.dart            лише запуск сервера
lib/warehouse_stock.dart   фасад: export усього публічного API
lib/src/                   реалізація
  cli/cli.dart             args, команди, коди завершення
  net/product_api.dart     http.Client, три рівні відмов
  server/service.dart      маршрути, middleware, сховища для сервісу
  storage/json_store.dart  products.json, потокове читання CSV
  (product, category, stock_level, ... – модель із ЛР 2 і 3)
test/                      60 тестів
data/sample.csv            вхідні дані для import
docs/                      звіти й виводи команд
```

Логіку не залишено в `bin/`: звідти її не можна імпортувати, а отже, і
протестувати. `lib/src/` ховає реалізацію від користувачів пакета; ззовні
доступний тільки фасад.

## Проєктні рішення

**Серіалізація вручну.** `Product.toJson` і `Product.fromJson` написано
вручну, без кодогенерації. `jsonDecode` повертає `dynamic`, тому результат
одразу присвоюється типу `Object?`, а `fromJson` перевіряє кожне поле шаблоном
з типом (`'quantity': final int quantity`). Це еквівалент явного приведення,
але неправильний тип дає `FormatException`, а не `TypeError`.

**Два рівні сховища.** `JsonProductStore` – файл JSON, спільний для CLI та
сервісу. Для сервісу є абстракція `ProductStore` з реалізаціями
`InMemoryProductStore` (тести) і `FileProductStore` (запуск).

**Потокове читання CSV.** `readLines` будує конвеєр
`openRead() → utf8.decoder → LineSplitter`, і `importCsv` обробляє рядки по
одному в `await for`, не тримаючи файл у пам’яті.

**Три рівні відмов мережі** (`ApiException`, запечатаний клас):
`ConnectionFailure` (немає з’єднання, помилка TLS, тайм-аут),
`HttpStatusFailure` (код не 2xx; `await` без помилки ще не означає успіху) і
`BadPayload` (не JSON або неочікувана форма). Це знайшло реальну помилку: у
першій версії ловився лише `SocketException`, а помилка сертифіката
(`HandshakeException`) завершувала програму необробленим винятком; тепер
ловиться весь `IOException`, див. `docs/lab4_cli_session.txt`.

**`http.Client` передається ззовні** і закривається в `finally`, а в тестах
його замінює `MockClient`, тож тести не виходять у мережу.

**Зовнішнє API.** `https://dummyjson.com/products` – відкритий REST API без
ключа. Його категорії відображаються на чотири категорії складу
(`apiCategories`), решта товарів пропускається; артикул будується з
префікса категорії та номера товару. Секретів у проєкті немає.

**Сервіс.** Обробники винесено в `lib/src/server/service.dart`, у `bin/`
лишився запуск. Помилки повертаються як `{"error": ..., "details": [...]}`.

## Залежності

| Пакет | Навіщо | Що розглядалося | Чому обрано |
|---|---|---|---|
| `path` | шляхи через `p.join` | конкатенація рядків з `/` або `\` | не залежить від платформи й роздільників |
| `args` | команди й опції | ручний розбір `List<String>` | готові довідка, `allowed`, `defaultsTo`, помилки |
| `http` | GET-запити до API | `dart:io` `HttpClient` | простіший API й `MockClient` для тестів |
| `shelf` | HTTP-сервер, `Middleware` | `dart:io` `HttpServer` напряму, `dart_frog` | офіційний мінімальний каркас; саме його вимагає завдання |
| `shelf_router` | маршрути `/items/<id>` | ручний розбір `request.url` | параметри шляху й методи з коробки |
| `test` (dev) | запуск `dart test` | власні `assert` | тести не входять у збірку застосунку, тому це `dev_dependencies` |
| `lints` (dev) | правила `dart analyze` | `flutter_lints`, `very_good_analysis` | офіційний набір команди Dart |

`dart pub deps`: 5 прямих залежностей, 2 `dev`, 45 транзитивних пакетів
(`docs/lab4_pub_deps.txt`). `dart pub outdated`: «Found no outdated packages»,
тож оновлювати нічого не потрібно (`docs/lab4_pub_outdated.txt`). Файл
`pubspec.lock` закомічено, бо це застосунок, а не бібліотека: він фіксує
відтворювані версії.

## Вживання `!`, `late`, `dynamic`

- Оператор `!` – не використовується.
- Тип `dynamic` – не використовується; `jsonDecode` присвоюється `Object?`;
  ввімкнено `strict-casts`, `strict-inference`, `strict-raw-types`.
- `late` – лише в тестах (`setUp` ініціалізує змінну перед кожним тестом).
- Приведення `as` – лише в тестах (`jsonDecode(...) as Map<String, Object?>`)
  і в `SkuText.withMaskedSkus` (`match as RegExpMatch`, бо `RegExp`
  завжди передає `RegExpMatch`).
- `firstWhere` без `orElse` у `Product._fromCells`: категорію вже перевірено.
- `// ignore: public_member_api_docs` у `delivery.dart` (первинний
  конструктор), `// ignore: unawaited_futures` у демонстраціях ЛР 3.

## Збірка

`dart compile exe bin/warehouse_stock.dart -o build/warehouse_stock.exe`:
6,9 МБ; запуск `--help` займає в середньому 36 мс проти 2071 мс для
`dart run` (`docs/lab4_compile_timing.txt`). Каталог `build/` у `.gitignore`.

## Контрольний список готовності

| № | Пункт | Стан |
|---|---|---|
| 1 | `dart analyze` без зауважень | `docs/lab4_analyze_output.txt` |
| 2 | `dart format` застосовано | так |
| 3 | `dart test` проходить | 60 тестів, `docs/lab4_test_output.txt` |
| 4 | документаційні коментарі до публічного API | `public_member_api_docs` без зауважень |
| 5 | README пояснює, що це і як запустити | цей файл |
| 6 | CHANGELOG описує версії | `CHANGELOG.md` |
| 7 | залежності актуальні, обґрунтовані | див. таблицю вище |
| 8 | секрети не в репозиторії, `.gitignore` | `.dart_tool/`, `build/` |
