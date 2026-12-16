import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'smart_refresh_test.dart' show host, list, advance;

void main() {
  for (final sync in [true, false]) {
    testWidgets('追加数据后收回 Footer 时同步滚动 $sync', (tester) async {
      final c = RefreshController();
      final scroller = ScrollController();
      final count = ValueNotifier(20);
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: c,
            enableScrollContentWhenLoaded: sync,
            enableAutoLoadMore: false,
            onLoadMore: () {
              count.value += 5;
              c.finishLoadMore();
            },
            child: ValueListenableBuilder<int>(
              valueListenable: count,
              builder: (_, rows, _) => list(count: rows, controller: scroller),
            ),
          ),
        ),
      );
      scroller.jumpTo(scroller.position.maxScrollExtent);
      await tester.pump();
      final position = scroller.offset;
      await tester.drag(find.byType(ListView), const Offset(0, -240));
      await advance(tester);
      expect(c.isLoading, isTrue);
      await advance(tester);
      expect(c.state, RefreshState.loadFinish);
      await advance(tester, const Duration(milliseconds: 550));
      await tester.pumpAndSettle();
      expect(c.offset, 0);
      expect(scroller.offset, closeTo(position + (sync ? 60 : 0), .01));
      await tester.pumpWidget(const SizedBox());
      count.dispose();
      scroller.dispose();
      c.dispose();
    });
  }

  testWidgets('顶部惯性越界按速度衰减，回弹时不触发刷新', (tester) async {
    final scroll = ScrollController(initialScrollOffset: 420);
    final c = RefreshController();
    double peak = 0;
    final states = <RefreshState>[];
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onRefresh: () => fail('惯性越界不能刷新'),
          onStateChanged: (_, next) => states.add(next),
          onMoving: (m) {
            if (m.offset > peak) peak = m.offset;
          },
          child: list(controller: scroll, count: 30),
        ),
      ),
    );
    await tester.fling(find.byType(ListView), const Offset(0, 180), 3500);
    await tester.pumpAndSettle(const Duration(milliseconds: 10));
    expect(scroll.offset, 0);
    expect(peak, inExclusiveRange(0, 35));
    expect(states, [
      RefreshState.pullDownToRefresh,
      RefreshState.pullDownCanceled,
      RefreshState.none,
    ]);
    expect(c.offset, 0);
    await tester.pumpWidget(const SizedBox());
    scroll.dispose();
    c.dispose();
  });

  testWidgets('惯性滚动抵达底部仅加载一次', (tester) async {
    final c = RefreshController();
    final scroll = ScrollController(initialScrollOffset: 600);
    var loads = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onLoadMore: () {
            loads++;
          },
          child: list(controller: scroll, count: 30),
        ),
      ),
    );
    await tester.fling(find.byType(ListView), const Offset(0, -200), 3700);
    for (int i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(scroll.offset, scroll.position.maxScrollExtent);
    expect(loads, 1);
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    scroll.dispose();
    c.dispose();
  });

  testWidgets('套用两个刷新容器时最内层消费手势', (tester) async {
    final outer = RefreshController();
    final inner = RefreshController();
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: outer,
          onRefresh: () {},
          child: SmartRefreshLayout(controller: inner, onRefresh: () {}, child: list()),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 340));
    await advance(tester);
    expect(outer.state, RefreshState.none);
    expect(inner.isRefreshing, isTrue);
    inner.closeHeaderOrFooter();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    outer.dispose();
    inner.dispose();
  });

  testWidgets('notificationPredicate 可选择只处理嵌套滚动的指定层', (tester) async {
    final controller = RefreshController();
    final depths = <int>{};
    Widget screen(int depth) => host(
      SmartRefreshLayout(
        controller: controller,
        onRefresh: () {},
        notificationPredicate: (notification) {
          if (notification is OverscrollNotification) depths.add(notification.depth);
          return notification.depth == depth;
        },
        child: SingleChildScrollView(child: SizedBox(height: 500, child: list(count: 30))),
      ),
    );
    await tester.pumpWidget(screen(0));
    await tester.dragFrom(const Offset(100, 60), const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(depths, contains(1));
    expect(controller.state, RefreshState.none);
    await tester.pumpWidget(screen(1));
    await tester.dragFrom(const Offset(100, 60), const Offset(0, 350));
    await advance(tester);
    expect(controller.isRefreshing, isTrue);
    controller.closeHeaderOrFooter();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });

  testWidgets('用户重新触摸列表可以中断同步滚动', (tester) async {
    final controller = RefreshController();
    final scroll = ScrollController();
    final count = ValueNotifier(20);
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: controller,
          enableAutoLoadMore: false,
          onLoadMore: () {
            count.value += 5;
            controller.finishLoadMore();
          },
          child: ValueListenableBuilder<int>(
            valueListenable: count,
            builder: (_, rows, _) => list(count: rows, controller: scroll),
          ),
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final before = scroll.offset;
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await advance(tester);
    await advance(tester);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pump(const Duration(milliseconds: 40));
    final interrupted = scroll.offset;
    expect(interrupted, inExclusiveRange(before, before + 60));
    final gesture = await tester.startGesture(const Offset(300, 200));
    await advance(tester);
    expect(scroll.offset, closeTo(interrupted, .01));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(controller.state, RefreshState.none);
    await tester.pumpWidget(const SizedBox());
    count.dispose();
    scroll.dispose();
    controller.dispose();
  });

  testWidgets('自定义边界和禁用状态不会发出请求', (tester) async {
    final c = RefreshController();
    for (final enabled in [true, false]) {
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: c,
            onRefresh: () => fail('禁止刷新'),
            enableRefresh: enabled,
            scrollBoundaryDecider: (_, top) => !top,
            child: list(),
          ),
        ),
      );
      await tester.drag(find.byType(ListView), const Offset(0, 340));
      await tester.pumpAndSettle();
      expect(c.state, RefreshState.none);
    }
    expect(c.autoRefresh(), isFalse);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('反向列表在屏幕底部向上拉起 Header', (tester) async {
    final c = RefreshController();
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          reverse: true,
          controller: c,
          onRefresh: () {},
          child: ListView(reverse: true, children: const [Text('第一行')]),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await advance(tester);
    expect(c.isRefreshing, isTrue);
    expect(tester.getCenter(find.text('正在刷新…')).dy, greaterThan(500));
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('移动过程不重新构建列表内容，替换控制器清理动画', (tester) async {
    var builds = 0;
    final old = RefreshController();
    final next = RefreshController();
    final child = Builder(
      builder: (_) {
        builds++;
        return list();
      },
    );
    Widget screen(RefreshController controller) =>
        host(SmartRefreshLayout(controller: controller, child: child));
    await tester.pumpWidget(screen(old));
    final before = builds;
    old.autoRefreshAnimationOnly();
    for (int i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(builds, before);
    await tester.pumpWidget(screen(next));
    await tester.pumpAndSettle();
    expect(old.isAttached, isFalse);
    expect(next.isAttached, isTrue);
    expect(next.state, RefreshState.none);
    await tester.pumpWidget(const SizedBox());
    old.dispose();
    next.dispose();
  });
}
