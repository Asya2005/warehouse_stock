import 'dart:async';
import 'dart:io';

import 'package:args/args.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:warehouse_stock/warehouse_stock.dart';

Future<void> main(List<String> arguments) async {
  final parser = ArgParser()
    ..addOption('port', abbr: 'p', defaultsTo: '8080', help: 'Порт сервісу.')
    ..addOption(
      'data-dir',
      abbr: 'd',
      defaultsTo: defaultDataDir,
      help: 'Каталог із файлом products.json.',
    )
    ..addFlag('help', abbr: 'h', negatable: false, help: 'Показати довідку.');
  final ArgResults results;
  try {
    results = parser.parse(arguments);
  } on FormatException catch (error) {
    stderr.writeln('Помилка: ${error.message}');
    exitCode = exitUsage;
    return;
  }
  if (results.flag('help')) {
    stdout.writeln('Запуск: dart run bin/server.dart [опції]\n${parser.usage}');
    return;
  }
  final port = int.tryParse(results.option('port') ?? '');
  if (port == null || port < 0 || port > 65535) {
    stderr.writeln('Помилка: порт має бути числом від 0 до 65535');
    exitCode = exitUsage;
    return;
  }

  final file = JsonProductStore(results.option('data-dir') ?? defaultDataDir);
  if ((await file.load()).isEmpty) {
    final demo = validateAll(
      parseAll(sampleLines).products,
      today: referenceDate,
    );
    await file.save(demo.valid);
    stdout.writeln('Файл порожній: записано ${demo.valid.length} демо-товарів');
  }
  final handler = buildHandler(FileProductStore(file), log: stdout.writeln);
  final server = await io.serve(handler, InternetAddress.loopbackIPv4, port);
  stdout.writeln('Сервіс слухає http://${server.address.host}:${server.port}');
  await ProcessSignal.sigint.watch().first;
  await server.close();
}
