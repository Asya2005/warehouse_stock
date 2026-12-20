/// Узагальнене сховище сутностей.
library;

import 'traits.dart';

/// Сховище сутностей, які вміють повідомляти власний ідентифікатор.
///
/// Обмеження `T extends Identifiable` дає змогу звертатися до `item.id`
/// всередині класу й не дозволяє покласти в сховище тип без ідентифікатора.
class Repository<T extends Identifiable> {
  final Map<String, T> _items = {};

  /// Кількість сутностей у сховищі.
  int get length => _items.length;

  /// Знімок усіх сутностей у порядку додавання.
  List<T> get all => List.unmodifiable(_items.values);

  /// Додає [item]; сутність із таким самим ідентифікатором замінюється.
  void add(T item) => _items[item.id] = item;

  /// Додає всі сутності з [items].
  void addAll(Iterable<T> items) => items.forEach(add);

  /// Сутність з ідентифікатором [id] або `null`.
  T? findById(String id) => _items[id];

  /// Сутності, для яких [test] істинний.
  Iterable<T> where(bool Function(T item) test) => _items.values.where(test);
}
