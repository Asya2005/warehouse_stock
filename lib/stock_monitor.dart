/// Потік подій про зміну залишків.
library;

import 'dart:async';

import 'stock_level.dart';

/// Подія: залишок товару [sku] став [quantity] одиниць.
class StockEvent {
  /// Створює подію про залишок [quantity] товару [sku].
  const StockEvent(this.sku, this.quantity);

  /// Артикул товару.
  final String sku;

  /// Новий залишок, шт.
  final int quantity;

  /// Стан залишку після події.
  StockLevel get level => StockLevel.fromQuantity(quantity);

  @override
  String toString() => 'StockEvent($sku, $quantity)';
}

/// Джерело подій про зміну залишків на основі [StreamController].
class StockMonitor {
  /// Створює монітор.
  ///
  /// За [broadcast] потік можна слухати багатьма підписниками одночасно;
  /// інакше він одноразовий: події, додані до підписки, буферизуються.
  StockMonitor({bool broadcast = false})
    : _controller = broadcast
          ? StreamController<StockEvent>.broadcast()
          : StreamController<StockEvent>();

  final StreamController<StockEvent> _controller;

  /// Потік подій.
  Stream<StockEvent> get events => _controller.stream;

  /// Повідомляє, що залишок товару [sku] тепер [quantity].
  void report(String sku, int quantity) =>
      _controller.add(StockEvent(sku, quantity));

  /// Передає в потік помилку [error] (потік при цьому не закривається).
  void fail(Object error) => _controller.addError(error);

  /// Закриває потік: підписники отримають подію завершення.
  Future<void> close() => _controller.close();
}

/// Конвеєр над потоком: лише події з малим або нульовим залишком, у вигляді
/// текстових попереджень; потік завершується після [limit] попереджень.
Stream<String> lowStockAlerts(Stream<StockEvent> events, {int limit = 3}) =>
    events
        .where((event) => event.level is! InStock)
        .map((event) => '${event.sku}: ${event.level.label}')
        .take(limit);
