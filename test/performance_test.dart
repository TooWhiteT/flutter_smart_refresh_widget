import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'smart_refresh_test.dart' show advance, host, list;

class _Probe extends CustomPainter {
  int paints = 0;

  @override
  void paint(Canvas canvas, Size size) => paints++;

  @override
  bool shouldRepaint(_Probe oldDelegate) => false;
}

void main() {
  for (final component in const <RefreshComponent>[
    ClassicsHeader(),
    MaterialHeader(),
    BezierRadarHeader(),
    PhoenixHeader(),
    FunGameHitBlockHeader(),
    BallPulseFooter(),
  ]) {
    testWidgets('${component.runtimeType} 持续动画只重绘指示器，停止后不再调度帧', (tester) async {
      final controller = RefreshController();
      final content = _Probe();
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: controller,
            header: component,
            footer: component,
            child: CustomPaint(painter: content),
          ),
        ),
      );
      final initialPaints = content.paints;
      if (component is BallPulseFooter) {
        controller.autoLoadMoreAnimationOnly();
      } else {
        controller.autoRefreshAnimationOnly();
      }
      await advance(tester);
      await advance(tester);
      expect(controller.state.isOpening, isTrue);
      final indicator = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter != null && w.painter != content,
      );
      final before = tester.widget<CustomPaint>(indicator);
      int ticks = 0;
      void repaint() => ticks++;
      before.painter!.addListener(repaint);
      for (var i = 0; i < 15; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      before.painter!.removeListener(repaint);
      expect(tester.widget<CustomPaint>(indicator), same(before));
      expect(ticks, greaterThan(0));
      expect(content.paints, initialPaints);
      controller.closeHeaderOrFooter();
      await tester.pumpAndSettle();
      expect(content.paints, initialPaints);
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });
  }

  testWidgets('同一状态下拖动不重复构建经典头部文字', (tester) async {
    var formats = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          header: ClassicsHeader(
            timeFormatter: (time) {
              formats++;
              return '上次更新 ${time.hour}';
            },
          ),
          child: list(),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(100, 30));
    for (int i = 0; i < 12; i++) {
      await gesture.moveBy(const Offset(0, 12));
      await tester.pump();
    }
    expect(find.text('下拉可以刷新'), findsOneWidget);
    expect(formats, 1);
    await gesture.moveBy(const Offset(0, 210));
    await tester.pump();
    expect(find.text('释放立即刷新'), findsOneWidget);
    await gesture.cancel();
    await tester.pumpAndSettle();
  });

  testWidgets('关闭 TickerMode 后停止动画，恢复后可继续刷新', (tester) async {
    final controller = RefreshController();
    final layout = SmartRefreshLayout(
      controller: controller,
      header: const PhoenixHeader(),
      child: list(),
    );
    Widget screen(bool enabled) => host(TickerMode(enabled: enabled, child: layout));
    await tester.pumpWidget(screen(true));
    controller.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(screen(false));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(controller.isRefreshing, isTrue);
    await tester.pumpWidget(screen(true));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pumpWidget(const SizedBox());
    expect(tester.binding.transientCallbackCount, 0);
    controller.dispose();
  });

  testWidgets('没有完成提示的 Footer 在新条目布局后再收起', (tester) async {
    final controller = RefreshController();
    final scroll = ScrollController();
    final rows = ValueNotifier(20);
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: controller,
          footer: const BallPulseFooter(),
          enableAutoLoadMore: false,
          minimumLoadingDuration: Duration.zero,
          onLoadMore: () async {
            rows.value += 5;
          },
          child: ValueListenableBuilder<int>(
            valueListenable: rows,
            builder: (_, count, _) => list(count: count, controller: scroll),
          ),
        ),
      ),
    );
    scroll.jumpTo(scroll.position.maxScrollExtent);
    await tester.pump();
    final before = scroll.offset;
    await tester.drag(find.byType(ListView), const Offset(0, -240));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(scroll.offset, closeTo(before + 60, .01));
    expect(controller.state, RefreshState.none);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    scroll.dispose();
    rows.dispose();
  });

  testWidgets('追加条目后的一次收起只发送一对滚动起止通知', (tester) async {
    final controller = RefreshController();
    final scroll = ScrollController();
    final items = ValueNotifier(20);
    var starts = 0;
    var ends = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: controller,
          enableAutoLoadMore: false,
          onLoadMore: () {
            items.value += 5;
            controller.finishLoadMore();
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n is ScrollStartNotification) starts++;
              if (n is ScrollEndNotification) ends++;
              return false;
            },
            child: ValueListenableBuilder<int>(
              valueListenable: items,
              builder: (_, count, _) => list(count: count, controller: scroll),
            ),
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
    expect(controller.state, RefreshState.loadFinish);
    starts = ends = 0;
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle(const Duration(milliseconds: 16));
    expect(scroll.offset, closeTo(before + 60, .01));
    expect(starts, 1);
    expect(ends, 1);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    scroll.dispose();
    items.dispose();
  });
}
