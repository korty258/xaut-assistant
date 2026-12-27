import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final envOutDir = Platform.environment['PROMO_OUT_DIR'];
  final outDirPath = (envOutDir != null && envOutDir.trim().isNotEmpty)
      ? envOutDir.trim()
      : '../qa_reports/promo_out/raw';
  final outDir = Directory(outDirPath);
  if (!outDir.existsSync()) {
    outDir.createSync(recursive: true);
  }

  await integrationDriver(
    onScreenshot: (
      String name,
      List<int> bytes, [
      Map<String, Object?>? args,
    ]) async {
      final safeName = name.endsWith('.png')
          ? name.substring(0, name.length - 4)
          : name;
      final file = File('${outDir.path}${Platform.pathSeparator}$safeName.png');
      await file.parent.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      stdout.writeln(
        '[promo_driver] Saved screenshot: ${file.path} (${bytes.length} bytes)',
      );
      return true;
    },
  );
}
