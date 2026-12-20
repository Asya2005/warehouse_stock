import 'dart:io';

import 'package:warehouse_stock/warehouse_stock.dart';

Future<void> main(List<String> arguments) async {
  exitCode = await runCli(arguments, out: stdout, err: stderr);
}
