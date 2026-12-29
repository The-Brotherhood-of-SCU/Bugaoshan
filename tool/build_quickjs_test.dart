import 'dart:io';
import 'dart:isolate';

/// 显式构建宿主机测试库。日常 flutter test 不调用本工具。
Future<void> main() async {
  final uri = await Isolate.resolvePackageUri(
    Uri.parse('package:flutter_qjs_next/flutter_qjs_next.dart'),
  );
  if (uri == null) {
    stderr.writeln('找不到 flutter_qjs_next，请先运行 flutter pub get。');
    exitCode = 1;
    return;
  }
  final root = File.fromUri(uri).parent.parent.path;
  const output = 'build/test-lib/quickjs';
  for (final args in [
    [
      '-S',
      'tool/quickjs_test',
      '-B',
      output,
      '-DQJS_ROOT=$root',
      '-DCMAKE_BUILD_TYPE=Debug',
    ],
    ['--build', output, '--config', 'Debug', '--parallel', '4'],
  ]) {
    final process = await Process.start(
      'cmake',
      args,
      mode: ProcessStartMode.inheritStdio,
    );
    final result = await process.exitCode;
    if (result != 0) {
      exitCode = result;
      return;
    }
  }
}
