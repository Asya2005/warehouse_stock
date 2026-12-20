# Сценарій відео для ЛР 4 (3–5 хвилин)

Запис екрана робить авторка роботи, відео розміщується на відеохостингу або в
хмарному сховищі з доступом за посиланням. Посилання вставляється у звіт і
в README.

Заздалегідь: `dart pub get`, вимкнути зайві вікна, перед записом видалити
`data/products.json`, щоб показати чистий запуск.

| Хв | Що показати | Що сказати |
|---|---|---|
| 0:00 | Структура проєкту в редакторі: `bin/`, `lib/src/`, `test/` | У `bin/` лише точки входу, уся логіка в `lib/src/`, фасад `lib/warehouse_stock.dart` експортує публічне API |
| 0:30 | `dart run bin/warehouse_stock.dart --help` | Три команди `import`, `list`, `fetch`, кілька опцій, коди завершення |
| 1:00 | `import data/sample.csv`, потім `list --low-stock` | CSV читається потоком через `openRead()`, пошкоджені рядки йдуть у stderr |
| 1:30 | Відкрити `data/products.json` | Серіалізація вручну: `toJson`/`fromJson` з перевіркою типів шаблонами |
| 2:00 | `fetch --limit 30`, потім `list --category home` | Запит через `http.Client`, закривається в `finally`; три рівні відмов |
| 2:40 | `fetch --base-url http://localhost:1/` і `fetch --base-url https://dummyjson.com/nope/`; `echo $LASTEXITCODE` | Відмова з’єднання (69) і код 404 (76); помилки в stderr |
| 3:10 | `dart run bin/server.dart --port 8080`; у другому вікні `curl` на `/items`, `/items/ELE-1001`, `/items/ELE-9999`, `POST /items` з поганим тілом | Обробники в `lib/`, middleware журналює запити, відповіді 200/404/400 |
| 4:00 | `dart test` і `dart analyze` | 60 тестів, мережа підмінена `MockClient`, зауважень немає |
| 4:30 | `build/warehouse_stock.exe --help` | Після `dart compile exe` запуск 36 мс проти 2071 мс для `dart run` |
