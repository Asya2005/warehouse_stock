/// Збереження товарів у файлі формату JSON і потокове читання CSV.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../product.dart';

/// Сховище товарів у файлі `products.json` у каталозі [directory].
class JsonProductStore {
  /// Створює сховище, яке тримає файл у каталозі [directory].
  const JsonProductStore(this.directory);

  /// Ім’я файлу з товарами.
  static const fileName = 'products.json';

  /// Каталог із даними.
  final String directory;

  /// Повний шлях до файлу з товарами.
  String get path => p.join(directory, fileName);

  /// Читає всі товари з файлу; якщо файлу ще немає, повертає порожній список.
  ///
  /// Кидає [FormatException], якщо вміст не є JSON-масивом товарів, і
  /// [FileSystemException], якщо файл не вдалося прочитати.
  Future<List<Product>> load() async {
    final file = File(path);
    if (!await file.exists()) return [];
    final Object? decoded = jsonDecode(await file.readAsString());
    if (decoded is! List<Object?>) {
      throw FormatException('очікувався масив товарів у $path');
    }
    return decoded.map((item) {
      if (item is Map<String, Object?>) return Product.fromJson(item);
      throw FormatException('елемент масиву не є об’єктом: $item');
    }).toList();
  }

  /// Записує [products] у файл, створюючи каталог за потреби.
  ///
  /// Кидає [FileSystemException], якщо записати файл не вдалося.
  Future<void> save(List<Product> products) async {
    final file = File(path);
    await file.parent.create(recursive: true);
    const encoder = JsonEncoder.withIndent('  ');
    final json = encoder.convert(products.map((p) => p.toJson()).toList());
    await file.writeAsString('$json\n');
  }
}

/// Читає текстовий файл [path] по рядках, не завантажуючи його в пам’ять
/// цілком.
Stream<String> readLines(String path) =>
    File(path)
        .openRead()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

/// Імпортує товари з CSV-файлу [path] потоково.
///
/// Порожні рядки й рядки-коментарі (з `#`) пропускаються. Повертає товари
/// та повідомлення про пошкоджені рядки з їхніми номерами у файлі.
Future<({List<Product> products, List<String> errors})> importCsv(
  String path,
) async {
  final products = <Product>[];
  final errors = <String>[];
  var lineNumber = 0;
  await for (final line in readLines(path)) {
    lineNumber++;
    if (line.trim().isEmpty || line.startsWith('#')) continue;
    final result = Product.tryParse(line);
    final product = result.product;
    if (product != null) {
      products.add(product);
    } else {
      errors.add('рядок $lineNumber: ${result.error}');
    }
  }
  return (products: products, errors: errors);
}
