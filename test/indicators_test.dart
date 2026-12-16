import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import 'smart_refresh_test.dart' show host, list, advance;

class _Recorder extends RefreshComponent {
  _Recorder(this.events);
  final List<String> events;

  @override
  void onInitialized(RefreshController controller, RefreshMetrics metrics) => events.add('init');
  @override
  void onReleased(RefreshMetrics metrics) => events.add('release');
  @override
  void onStartAnimator(RefreshMetrics metrics) => events.add('start');
  @override
  Duration onFinish(RefreshMetrics metrics) {
    events.add('finish');
    return const Duration(milliseconds: 420);
  }

  @override
  Widget build(BuildContext context, RefreshMetrics metrics) => Text('进度 ${metrics.percent}');
}

void main() {
  const components = <RefreshComponent>[
    ClassicsHeader(),
    ClassicsFooter(),
    BallPulseFooter(),
    MaterialHeader(),
    MaterialHeader(showBezierWave: true),
    BezierRadarHeader(enableHorizontalDrag: true),
    DeliveryHeader(),
    DropBoxHeader(),
    PhoenixHeader(),
    TaurusHeader(),
    StoreHouseHeader(),
    WaterDropHeader(),
    WaveSwipeHeader(),
    FlyRefreshHeader(),
    BezierCircleHeader(),
    FunGameHitBlockHeader(),
    FunGameCatchHeader(),
  ];
  for (final entry in components.indexed) {
    final (i, component) = entry;
    testWidgets('绘制与卸载 $i · ${component.runtimeType}', (tester) async {
      final controller = RefreshController();
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: controller,
            header: component,
            footer: component,
            enableAutoLoadMore: false,
            enableLoadMore: true,
            child: list(),
          ),
        ),
      );
      for (final top in [true, false]) {
        if (top) {
          controller.autoRefreshAnimationOnly();
        } else {
          controller.autoLoadMoreAnimationOnly();
        }
        await advance(tester, const Duration(milliseconds: 100));
        await advance(tester);
        await advance(tester);
        expect(controller.state, top ? RefreshState.refreshing : RefreshState.loading);
        for (final time in [150, 300, 420, 600, 775]) {
          await advance(tester, Duration(milliseconds: time));
        }
        if (top) {
          controller.finishRefresh();
        } else {
          controller.finishLoadMore();
        }
        await advance(tester, const Duration(milliseconds: 140));
        await advance(tester, const Duration(seconds: 2));
        await tester.pumpAndSettle();
        expect(controller.state, RefreshState.none);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    });
  }

  for (final style in SpinnerStyle.values) {
    testWidgets('布局模式 $style 跨越阈值后取消', (tester) async {
      final c = RefreshController();
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: c,
            header: ClassicsHeader(spinnerStyle: style),
            child: list(),
          ),
        ),
      );
      final drag = await tester.startGesture(const Offset(100, 20));
      await drag.moveBy(const Offset(0, 25));
      for (final distance in [5.0, 30.0, 270.0]) {
        await drag.moveBy(Offset(0, distance));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      expect(c.state, RefreshState.releaseToRefresh);
      await drag.cancel();
      await tester.pumpAndSettle();
      expect(c.state, RefreshState.none);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }

  testWidgets('绘制组件播报刷新状态，自定义文案随加载和完成切换', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = RefreshController();
    Widget screen(RefreshStrings strings) => host(
      SmartRefreshDefaults(
        semanticsStrings: strings,
        child: SmartRefreshLayout(
          controller: controller,
          header: const MaterialHeader(),
          footer: const BallPulseFooter(),
          child: list(),
        ),
      ),
    );
    await tester.pumpWidget(screen(const RefreshStrings()));
    controller.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(find.bySemanticsLabel('正在刷新…'), findsOneWidget);
    await tester.pumpWidget(screen(const RefreshStrings.english()));
    expect(find.bySemanticsLabel('Refreshing…'), findsOneWidget);
    controller.finishRefresh(success: false);
    await tester.pump();
    expect(find.bySemanticsLabel('Refresh Failed'), findsOneWidget);
    await tester.pumpAndSettle();
    controller.autoLoadMoreAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(find.bySemanticsLabel('Loading…'), findsOneWidget);
    controller.finishLoadMoreWithNoMoreData();
    await tester.pump();
    expect(find.bySemanticsLabel('No More Data'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('No More Data'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    semantics.dispose();
  });

  testWidgets('组件生命周期、全局默认与延迟收起', (tester) async {
    final events = <String>[];
    final c = RefreshController();
    await tester.pumpWidget(
      host(
        SmartRefreshDefaults(
          header: _Recorder(events),
          child: SmartRefreshLayout(controller: c, child: list()),
        ),
      ),
    );
    c.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(events, ['init', 'release', 'start']);
    expect(find.text('进度 1.0'), findsOneWidget);
    c.finishRefresh();
    await advance(tester);
    expect(c.state, RefreshState.refreshFinish);
    expect(events.last, 'finish');
    await advance(tester);
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.none);
  });
}
