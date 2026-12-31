import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';

/// Runs a paginated inbox using only Flutter and the refresh package.
void main() => runApp(
  WidgetsApp(
    color: const Color(0xffffffff),
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Color(0xff142f36), fontSize: 16),
    builder: (_, _) => const ColoredBox(
      color: Color(0xffffffff),
      child: SafeArea(child: _Inbox()),
    ),
  ),
);

class _Inbox extends StatefulWidget {
  const _Inbox();

  @override
  State<_Inbox> createState() => _InboxState();
}

class _InboxState extends State<_Inbox> {
  final refresh = RefreshController();
  int count = 20;

  @override
  void dispose() {
    refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SmartRefreshLayout(
    controller: refresh,
    header: const ClassicsHeader(strings: RefreshStrings.english()),
    footer: const ClassicsFooter(strings: RefreshStrings.english()),
    onRefresh: () async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (mounted) setState(() => count = 20);
    },
    onLoadMore: () async {
      await Future<void>.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;
      setState(() => count += 10);
      if (count >= 40) refresh.finishLoadMoreWithNoMoreData();
    },
    child: ListView.builder(
      itemCount: count,
      itemExtent: 56,
      itemBuilder: (_, i) =>
          Padding(padding: const EdgeInsets.all(16), child: Text('Message ${i + 1}')),
    ),
  );
}
