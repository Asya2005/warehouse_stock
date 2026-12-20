/// Асинхронне сховище сутностей із імітованою затримкою джерела даних.
library;

import 'traits.dart';

/// Затримка однієї операції сховища за замовчуванням.
const defaultLatency = Duration(milliseconds: 300);

/// Інтервал між сутностями в потоці [AsyncRepository.watchAll].
const defaultStreamInterval = Duration(milliseconds: 100);

/// Сутність із заданим ідентифікатором не знайдено.
class NotFoundException implements Exception {
  /// Створює виняток для ідентифікатора [id].
  const NotFoundException(this.id);

  /// Ідентифікатор, якого немає у сховищі.
  final String id;

  @override
  String toString() => 'NotFoundException: сутність «$id» не знайдено';
}

/// Асинхронне сховище сутностей предметної області.
///
/// Кожна операція повертає [Future]: джерело даних імітується затримкою
/// [latency], справжні файли й мережа з’являться в лабораторній роботі 4.
class AsyncRepository<T extends Identifiable> {
  /// Створює порожнє сховище із затримкою операцій [latency] і інтервалом
  /// між елементами потоку [streamInterval].
  AsyncRepository({
    this.latency = defaultLatency,
    this.streamInterval = defaultStreamInterval,
  });

  /// Затримка однієї операції.
  final Duration latency;

  /// Інтервал між елементами потоку [watchAll].
  final Duration streamInterval;

  final Map<String, T> _items = {};

  /// Скільки сутностей уже збережено.
  int get length => _items.length;

  /// Повертає сутність за ідентифікатором [id] або `null`.
  Future<T?> load(String id) async {
    await Future<void>.delayed(latency);
    return _items[id];
  }

  /// Повертає сутність за ідентифікатором [id].
  ///
  /// Завершується [NotFoundException], якщо такої сутності немає.
  Future<T> loadOrThrow(String id) async {
    final item = await load(id);
    if (item == null) throw NotFoundException(id);
    return item;
  }

  /// Зберігає [item]; сутність із таким самим ідентифікатором замінюється.
  Future<void> save(T item) async {
    await Future<void>.delayed(latency);
    _items[item.id] = item;
  }

  /// Видаляє сутність з ідентифікатором [id].
  ///
  /// Повертає `true`, якщо сутність існувала.
  Future<bool> remove(String id) async {
    await Future<void>.delayed(latency);
    return _items.remove(id) != null;
  }

  /// Видає збережені сутності по одній з інтервалом [streamInterval].
  ///
  /// Потік лінивий: тіло генератора не виконується, доки хтось не підпишеться.
  /// Для обходу береться знімок, тому зміни сховища під час обходу
  /// не ламають ітерацію.
  Stream<T> watchAll() async* {
    for (final item in [..._items.values]) {
      await Future<void>.delayed(streamInterval);
      yield item;
    }
  }
}
