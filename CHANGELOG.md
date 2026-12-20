# Журнал змін

Формат – [Keep a Changelog](https://keepachangelog.com/uk/1.1.0/).

## 4.0.0

### Додано
- Структура пакета: фасад `lib/warehouse_stock.dart`, реалізація в `lib/src/`.
- Консольний застосунок на `args`: команди `import`, `list`, `fetch`, довідка,
  коди завершення, помилки в `stderr`.
- Збереження товарів у `products.json`, `Product.toJson` і `Product.fromJson`.
- Потокове читання CSV через `openRead()`.
- HTTP-клієнт зовнішнього REST API із трьома рівнями відмов.
- HTTP-сервіс на `shelf`: `GET /items`, `GET /items/<id>`, `POST /items`,
  `requestLogger`.
- Залежності `path`, `args`, `http`, `shelf`, `shelf_router`.
- 30 нових модульних тестів (разом 60).

### Змінено
- `bin/warehouse_stock.dart` лишає лише точку входу.

## 3.0.0

### Додано
- Асинхронне сховище `AsyncRepository`, потік подій `StockMonitor`, важке
  обчислення в `Isolate.run`; лінти `unawaited_futures`, `discarded_futures`.
- 14 асинхронних тестів.

## 2.0.0

### Додано
- Об’єктна модель: `Product`, `Category`, запечатаний `StockLevel`, домішка
  `Aging`, розширення, `Repository<T>`, `Delivery` на первинному конструкторі.

### Змінено
- Функції ЛР 1 працюють з об’єктами замість записів.

## 1.0.0

### Додано
- Розбір, перевірка й агрегація складських залишків функціями й записами.
