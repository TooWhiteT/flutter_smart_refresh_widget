import 'dart:io';

/// 生成本地 API 文档，修正 README 在 doc/api 目录下的文件链接与中文标题锚点。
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
      final content = section[0]!.replaceAllMapped(
        RegExp(r'<h2 id="[^"]*">([\u4e00-\u9fff]+)</h2>'),
        (title) => '<h2 id="${title[1]}">${title[1]}</h2>',
      );
      return content.replaceAllMapped(RegExp('href="([^"]+)"'), (link) {
        final target = Uri.parse(link[1]!);
        if (target.hasScheme || target.hasAuthority || target.path.isEmpty) return link[0]!;
        if (File.fromUri(index.parent.uri.resolve(target.path)).existsSync()) return link[0]!;
        if (!File.fromUri(root.uri.resolve(target.path)).existsSync()) {
          throw StateError('README 中的文件不存在  $target');
        }
        return 'href="../../$target"';
      });
    },
  );
  await index.writeAsString(page);
}
