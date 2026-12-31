import 'dart:io';

/// 统一校验包和独立 example。失败时将子进程退出码交给 CI。
Future<void> main(List<String> args) async {
  if (args.isNotEmpty && (args.length > 1 || args.single != '--offline')) {
    stderr.writeln('用法  dart tool/check.dart [--offline]');
    exitCode = 64;
    return;
  }
  final root = File.fromUri(Platform.script).parent.parent;
  final flutter = File(Platform.resolvedExecutable).parent.parent.parent.parent.parent;
  final bin = Directory.fromUri(flutter.uri.resolve('bin/'));
  final suffix = Platform.isWindows ? '.bat' : '';
  final commands = [
    ('.', 'flutter', ['pub', 'get', ...args]),
    (
      '.',
      'dart',
      [
        'format',
        '--output=none',
        '--set-exit-if-changed',
        'lib',
        'test',
        'tool',
        'example/main.dart',
        'example/lib',
        'example/test',
        'example/benchmark',
      ],
    ),
    ('.', 'dart', ['analyze', '--fatal-infos']),
    ('.', 'flutter', ['test', '--no-pub', '--reporter', 'expanded']),
    ('example', 'flutter', ['test', '--no-pub', '--reporter', 'expanded']),
  ];
  for (final (path, command, arguments) in commands) {
    final executable = File.fromUri(bin.uri.resolve('$command$suffix'));
    stdout.writeln('\n[$path] $command ${arguments.join(' ')}');
    final run = await Process.start(
      executable.existsSync() ? executable.path : command,
      arguments,
      workingDirectory: Directory.fromUri(root.uri.resolve(path)).path,
      mode: ProcessStartMode.inheritStdio,
      runInShell: Platform.isWindows,
    );
    final code = await run.exitCode;
    if (code != 0) {
      exitCode = code;
      return;
    }
  }
}
