import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'smart_refresh_test.dart' show advance, host;

// #region firstPage
class _FirstPage extends StatefulWidget {
  const _FirstPage({required this.reload});

  final Future<void> Function() reload;

  @override
  State<_FirstPage> createState() => _FirstPageState();
}

class _FirstPageState extends State<_FirstPage> {
  final refresh = RefreshController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refresh.autoRefresh();
    });
  }

  @override
  void dispose() {
    refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SmartRefreshLayout(
    controller: refresh,
    onRefresh: widget.reload,
    child: ListView(children: const [Text('第一页')]),
  );
}
// #endregion firstPage

void main() {
  testWidgets('文档示例 · 下拉等待异步操作完成', (tester) async {
    // #region basic
    Widget messages(List<String> items, Future<void> Function() reload) {
      return SmartRefreshLayout(
        onRefresh: reload,
        child: ListView.builder(itemCount: items.length, itemBuilder: (_, i) => Text(items[i])),
      );
    }
    // #endregion basic

    final pending = Completer<void>();
    await tester.pumpWidget(host(messages(['消息'], () => pending.future)));
    await tester.drag(find.byType(ListView), const Offset(0, 330));
    await advance(tester);
    expect(find.text('正在刷新…'), findsOneWidget);
    pending.complete();
    await tester.pump();
    await advance(tester);
    expect(find.text('刷新完成'), findsOneWidget);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(find.text('刷新完成'), findsNothing);
  });

  testWidgets('文档示例 · 首帧触发，卸载时释放控制器', (tester) async {
    int calls = 0;
    await tester.pumpWidget(
      host(
        _FirstPage(
          reload: () async {
            calls++;
          },
        ),
      ),
    );
    await advance(tester);
    await advance(tester);
    expect(calls, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('文档示例 · 末页阻止继续加载，刷新后恢复分页', (tester) async {
    // #region pagination
    Widget feed({
      required RefreshController controller,
      required Future<void> Function() reload,
      required Future<bool> Function() appendPage,
      required Widget list,
    }) {
      return SmartRefreshLayout(
        controller: controller,
        footer: const BallPulseFooter(),
        onRefresh: reload,
        onLoadMore: () async {
          // 业务层追加数据，返回是否还有下一页。
          final hasNextPage = await appendPage();
          if (!hasNextPage && controller.isLoading) {
            controller.finishLoadMoreWithNoMoreData();
          }
        },
        child: list,
      );
    }
    // #endregion pagination

    final controller = RefreshController();
    final rows = ValueNotifier(2);
    await tester.pumpWidget(
      host(
        feed(
          controller: controller,
          reload: () async {
            rows.value = 2;
          },
          appendPage: () async {
            rows.value += 1;
            return false;
          },
          list: ValueListenableBuilder<int>(
            valueListenable: rows,
            builder: (_, count, _) =>
                ListView.builder(itemCount: count, itemBuilder: (_, i) => Text('第 ${i + 1} 行')),
          ),
        ),
      ),
    );
    expect(find.text('第 3 行'), findsNothing);
    expect(controller.autoLoadMore(), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('第 3 行'), findsOneWidget);
    expect(controller.noMoreData, isTrue);
    expect(controller.autoLoadMore(), isFalse);
    expect(controller.autoRefresh(), isTrue);
    await advance(tester);
    await advance(tester);
    await advance(tester);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(controller.noMoreData, isFalse);
    expect(find.text('第 3 行'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    rows.dispose();
    controller.dispose();
  });

  testWidgets('文档示例 · 同步事件由调用方回报刷新结果', (tester) async {
    // #region manual
    Widget manualFeed(
      RefreshController controller,
      void Function(void Function(bool success) done) request,
    ) {
      return SmartRefreshLayout(
        controller: controller,
        onRefresh: () {
          request((success) {
            controller.finishRefresh(success: success);
          });
        },
        child: ListView(children: const [Text('收件箱')]),
      );
    }
    // #endregion manual

    final controller = RefreshController();
    late void Function(bool) complete;
    await tester.pumpWidget(host(manualFeed(controller, (done) => complete = done)));
    controller.autoRefresh();
    await advance(tester);
    await advance(tester);
    expect(controller.isRefreshing, isTrue);
    complete(false);
    await tester.pump();
    expect(find.text('刷新失败'), findsOneWidget);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('文档示例 · 自定义指示器和默认文案', (tester) async {
    // #region custom
    final header = CustomRefreshComponent(
      spinnerStyle: SpinnerStyle.fixedBehind,
      builder: (context, metrics) {
        final label = switch (metrics.state) {
          RefreshState.refreshing => '同步中',
          RefreshState.refreshFinish => metrics.success ? '已同步' : '同步失败',
          RefreshState.releaseToRefresh => '松手同步',
          _ => '下拉同步',
        };
        return Center(child: Semantics(liveRegion: true, child: Text(label)));
      },
    );
    // #endregion custom

    // #region defaults
    Widget withDefaults(RefreshComponent header, Widget child) {
      return SmartRefreshDefaults(
        header: header,
        footer: const BallPulseFooter(),
        semanticsStrings: const RefreshStrings.english(),
        child: child,
      );
    }
    // #endregion defaults

    final controller = RefreshController();
    await tester.pumpWidget(
      host(withDefaults(header, SmartRefreshLayout(controller: controller, child: ListView()))),
    );
    expect(controller.autoLoadMore(), isFalse);
    controller.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(find.text('同步中'), findsOneWidget);
    controller.closeHeaderOrFooter();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('文档示例 · 打开和关闭二楼', (tester) async {
    // #region floor
    Widget home(RefreshController controller, Future<void> Function() reload) {
      return SmartRefreshLayout(
        controller: controller,
        onRefresh: reload,
        header: TwoLevelHeader(
          floorRate: 1.9,
          child: Center(
            child: GestureDetector(onTap: controller.finishTwoLevel, child: const Text('返回列表')),
          ),
        ),
        child: ListView(children: const [Text('首页')]),
      );
    }
    // #endregion floor

    final controller = RefreshController();
    await tester.pumpWidget(host(home(controller, () async {})));
    expect(controller.openTwoLevel(), isTrue);
    await tester.pumpAndSettle();
    expect(controller.state, RefreshState.twoLevel);
    await tester.tap(find.text('返回列表'));
    await tester.pumpAndSettle();
    expect(controller.state, RefreshState.none);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
}
