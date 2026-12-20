/// Консольний застосунок: розбір аргументів і команди `import`, `list`,
/// `fetch`.
library;

import 'dart:io';

import 'package:args/args.dart';
import 'package:http/http.dart' as http;

import '../analytics.dart';
import '../category.dart';
import '../extensions.dart';
import '../net/product_api.dart';
import '../product.dart';
import '../report.dart';
import '../storage/json_store.dart';
import '../validation.dart';

/// Успішне завершення.
const exitOk = 0;

/// Неправильне використання: невідома команда чи опція.
const exitUsage = 64;

/// Пошкоджені дані (JSON у файлі чи відповідь API).
const exitData = 65;

/// Мережа недоступна.
const exitUnavailable = 69;

/// Помилка читання чи запису файлу.
const exitIo = 74;

/// Сервер відповів кодом, відмінним від 2xx.
const exitProtocol = 76;

/// Каталог із даними за замовчуванням.
const defaultDataDir = 'data';

/// Скільки товарів просити в API за замовчуванням.
const defaultFetchLimit = 30;

/// Будує розбирач аргументів командного рядка.
///
/// Глобальні опції: `--data-dir` і `--help`. Команди: `import` (без опцій),
/// `list` (`--category`, `--sort`, `--low-stock`) і `fetch` (`--limit`,
/// `--base-url`).
ArgParser buildParser() {
  final list = ArgParser()
    ..addOption(
      'category',
      abbr: 'c',
      allowed: Category.values.map((category) => category.name),
      help: 'Показати лише товари цієї категорії.',
    )
    ..addOption(
      'sort',
      abbr: 's',
      allowed: ['sku', 'price', 'quantity'],
      defaultsTo: 'sku',
      help: 'За чим упорядкувати.',
    )
    ..addFlag(
      'low-stock',
      negatable: false,
      help: 'Лише товари з малим або нульовим залишком.',
    );
  final fetch = ArgParser()
    ..addOption(
      'limit',
      abbr: 'n',
      defaultsTo: '$defaultFetchLimit',
      help: 'Скільки товарів просити в API.',
    )
    ..addOption(
      'base-url',
      defaultsTo: '$defaultApiBase',
      help: 'Базова адреса REST API.',
    );
  return ArgParser()
    ..addOption(
      'data-dir',
      abbr: 'd',
      defaultsTo: defaultDataDir,
      help: 'Каталог із файлом products.json.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Показати довідку.')
    ..addCommand('import', ArgParser())
    ..addCommand('list', list)
    ..addCommand('fetch', fetch);
}

/// Текст довідки з описом команд і їхніх опцій.
String usageText(ArgParser parser) {
  final buffer = StringBuffer()
    ..writeln('Складські залишки крамниці.')
    ..writeln()
    ..writeln('Використання: warehouse_stock [опції] <команда> [аргументи]')
    ..writeln()
    ..writeln('Опції:')
    ..writeln(parser.usage)
    ..writeln()
    ..writeln('Команди:')
    ..writeln('  import <файл.csv>  імпортувати товари з CSV у products.json')
    ..writeln('  list               показати збережені товари')
    ..writeln(parser.commands['list']?.usage)
    ..writeln('  fetch              завантажити товари із зовнішнього REST API')
    ..writeln(parser.commands['fetch']?.usage)
    ..writeln()
    ..writeln(
      'Коди завершення: $exitOk – успіх, $exitUsage – неправильне '
      'використання, $exitData – пошкоджені дані, $exitUnavailable – '
      'мережа недоступна, $exitIo – помилка файлу, $exitProtocol – '
      'сервер відповів не 2xx.',
    );
  return buffer.toString().trimRight();
}

/// Об’єднує товари за артикулом: новіші замінюють наявні.
List<Product> mergeBySku(List<Product> existing, List<Product> incoming) {
  final bySku = {
    for (final product in existing) product.sku: product,
    for (final product in incoming) product.sku: product,
  };
  return bySku.values.toList();
}

/// Виконує консольний застосунок і повертає код завершення.
///
/// Результати йдуть у [out], помилки – у [err]. HTTP-клієнт створює
/// [createClient] (у тестах підставляється `MockClient`) і закриває після
/// використання. Поточну дату дає [clock].
Future<int> runCli(
  List<String> arguments, {
  required StringSink out,
  required StringSink err,
  http.Client Function() createClient = http.Client.new,
  DateTime Function() clock = DateTime.now,
}) async {
  final parser = buildParser();
  final ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (error) {
    err
      ..writeln('Помилка: ${error.message}')
      ..writeln('Довідка: warehouse_stock --help');
    return exitUsage;
  }
  final command = results.command;
  if (results.flag('help')) {
    out.writeln(usageText(parser));
    return exitOk;
  }
  if (command == null) {
    err
      ..writeln('Потрібна команда: import, list або fetch.')
      ..writeln(usageText(parser));
    return exitUsage;
  }
  final store = JsonProductStore(results.option('data-dir') ?? defaultDataDir);
  final now = clock();
  final today = DateTime.utc(now.year, now.month, now.day);
  try {
    return switch (command.name) {
      'import' => await _import(command, store, today, out, err),
      'list' => await _list(command, store, out),
      'fetch' => await _fetch(command, store, today, out, createClient),
      _ => exitUsage,
    };
  } on FileSystemException catch (error) {
    final path = error.path;
    err.writeln(
      'Помилка файлу: ${error.message}${path == null ? '' : ' ($path)'}',
    );
    return exitIo;
  } on FormatException catch (error) {
    err.writeln('Некоректні дані: ${error.message}');
    return exitData;
  } on ApiException catch (error) {
    err.writeln('Помилка API: ${error.message}');
    return switch (error) {
      ConnectionFailure() => exitUnavailable,
      HttpStatusFailure() => exitProtocol,
      BadPayload() => exitData,
    };
  }
}

Future<int> _import(
  ArgResults command,
  JsonProductStore store,
  DateTime today,
  StringSink out,
  StringSink err,
) async {
  if (command.rest.isEmpty) {
    err.writeln('Вкажіть шлях до CSV-файлу: import <файл.csv>');
    return exitUsage;
  }
  final imported = await importCsv(command.rest.first);
  final checked = validateAll(imported.products, today: today);
  for (final problem in [...imported.errors, ...checked.violations]) {
    err.writeln('Пропущено: $problem');
  }
  final merged = mergeBySku(await store.load(), checked.valid);
  await store.save(merged);
  out.writeln(
    'Імпортовано ${checked.valid.length} товарів, '
    'пошкоджених рядків: ${imported.errors.length}, '
    'відхилено перевіркою: ${checked.violations.length}. '
    'Усього у файлі: ${merged.length}.',
  );
  return exitOk;
}

Future<int> _list(
  ArgResults command,
  JsonProductStore store,
  StringSink out,
) async {
  var items = await store.load();
  final category = command.option('category');
  if (category != null) {
    items = items.where((p) => p.category.name == category).toList();
  }
  if (command.flag('low-stock')) items = lowStock(items);
  items = switch (command.option('sort')) {
    'price' => sortByPrice(items),
    'quantity' => sortByQuantity(items),
    _ => ([...items]..sort((a, b) => a.sku.compareTo(b.sku))),
  };
  for (final product in items) {
    out.writeln(
      '${product.sku} | ${product.name} | ${product.category} | '
      '${product.quantity} шт. | ${formatMoney(product.price)}',
    );
  }
  final (:count, :value) = items.summary;
  out.writeln('Усього: $count, вартість залишків: ${formatMoney(value)}');
  return exitOk;
}

Future<int> _fetch(
  ArgResults command,
  JsonProductStore store,
  DateTime today,
  StringSink out,
  http.Client Function() createClient,
) async {
  final limit = int.tryParse(command.option('limit') ?? '');
  final baseUri = Uri.tryParse(command.option('base-url') ?? '');
  if (limit == null || limit < 1 || baseUri == null) {
    throw const FormatException(
      '--limit має бути додатним числом, а '
      '--base-url – коректною адресою',
    );
  }
  final client = createClient();
  final List<Product> fetched;
  try {
    fetched = await ProductApiClient(
      client,
      baseUri: baseUri,
    ).fetchProducts(limit: limit);
  } finally {
    client.close();
  }
  final checked = validateAll(fetched, today: today);
  final merged = mergeBySku(await store.load(), checked.valid);
  await store.save(merged);
  out.writeln(
    'Завантажено ${checked.valid.length} товарів (потрібних категорій), '
    'усього у файлі: ${merged.length}.',
  );
  return exitOk;
}
