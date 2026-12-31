import 'dart:io';

/// 生成本地 API 文档，修正 README 在 doc/api 目录下的文件链接和图片路径。
Future<void> main() async {
  final root = File.fromUri(Platform.script).parent.parent;
  final dartdoc = await Process.start(
    Platform.resolvedExecutable,
    ['doc'],
    workingDirectory: root.path,
    mode: ProcessStartMode.inheritStdio,
  );
  final result = await dartdoc.exitCode;
  if (result != 0) {
    exitCode = result;
    return;
  }

  final index = File.fromUri(root.uri.resolve('doc/api/index.html'));
  final html = await index.readAsString();
  // 仅处理 README 区域，保留 Dartdoc 自身的导航、资源和 API 链接。
  final page = html.replaceFirstMapped(
    RegExp(r'<section class="desc markdown">.*?</section>', dotAll: true),
    (section) {
      return section[0]!.replaceAllMapped(RegExp(r'(href|src)="([^"]+)"'), (link) {
        final target = Uri.parse(link[2]!);
        if (target.hasScheme || target.hasAuthority || target.path.isEmpty) return link[0]!;
        if (File.fromUri(index.parent.uri.resolve(target.path)).existsSync()) return link[0]!;
        if (!File.fromUri(root.uri.resolve(target.path)).existsSync()) {
          throw StateError('README 中的文件不存在  $target');
        }
        return '${link[1]}="../../$target"';
      });
    },
  );
  await index.writeAsString(page);
}
