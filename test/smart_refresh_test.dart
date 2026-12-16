import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget child) => MediaQuery(
  data: const MediaQueryData(size: Size(800, 600)),
  child: Directionality(textDirection: TextDirection.ltr, child: child),
);

Widget list({int count = 2, ScrollController? controller, ScrollPhysics? physics}) =>
    ListView.builder(
      itemExtent: 60,
      itemCount: count,
      controller: controller,
      physics: physics,
      itemBuilder: (_, index) => Text('row $index'),
    );

const rebound = Duration(milliseconds: 320);
Future<void> advance(WidgetTester tester, [Duration by = rebound]) async {
  await tester.pump();
  await tester.pump(by);
  await tester.pump();
}

void main() {
  late RefreshController c;

  setUp(() => c = RefreshController());
  tearDown(() => c.dispose());

  test('状态分类和头尾互换与原库一致', () {
    expect(RefreshState.values, hasLength(17));
    for (final state in RefreshState.values) {
      expect(state.toHeader().toFooter(), state.toFooter());
      expect(state.toFooter().toHeader(), state.toHeader());
    }
    expect(RefreshState.values.where((s) => s.isDragging), hasLength(5));
    expect(RefreshState.values.where((s) => s.isTwoLevel), hasLength(4));
    expect(const ViscousFluidCurve().transform(.5), closeTo(.969, .002));
    expect(c.autoRefresh(), isFalse);
  });

  testWidgets('短列表下拉越过阈值，松手回到停留高度后刷新，最后自动收起', (tester) async {
    final request = Completer<void>();
    final states = <RefreshState>[];
    var calls = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onRefresh: () {
            calls++;
            return request.future;
          },
          onStateChanged: (_, next) => states.add(next),
          child: list(),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(300, 80));
    await gesture.moveBy(const Offset(0, 24));
    await gesture.moveBy(const Offset(0, 80));
    await tester.pump();
    expect(c.state, RefreshState.pullDownToRefresh);
    expect(c.offset, inInclusiveRange(20, 40));
    await gesture.moveBy(const Offset(0, 240));
    await tester.pump();
    expect(c.state, RefreshState.releaseToRefresh);
    expect(find.text('释放立即刷新'), findsOneWidget);
    expect(calls, 0);
    await gesture.up();
    expect(c.state, RefreshState.refreshReleased);
    await advance(tester);
    expect(calls, 1);
    expect(c.offset, 100);
    expect(c.autoRefresh(), isFalse);
    expect(c.isRefreshing, isTrue);
    request.complete();
    await advance(tester);
    expect(c.state, RefreshState.refreshFinish);
    expect(find.text('刷新完成'), findsOneWidget);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(states, [
      RefreshState.pullDownToRefresh,
      RefreshState.releaseToRefresh,
      RefreshState.refreshReleased,
      RefreshState.refreshing,
      RefreshState.refreshFinish,
      RefreshState.none,
    ]);
    expect(c.offset, 0);
  });

  testWidgets('拉回阈值内取消，列表没有额外滚动', (tester) async {
    final scroller = ScrollController();
    final states = <RefreshState>[];
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onStateChanged: (_, next) => states.add(next),
          onRefresh: () => fail('误触发刷新'),
          child: list(count: 30, controller: scroller),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(200, 40));
    await gesture.moveBy(const Offset(0, 24));
    await gesture.moveBy(const Offset(0, 320));
    await tester.pump();
    expect(c.state, RefreshState.releaseToRefresh);
    await gesture.moveBy(const Offset(0, -220));
    expect(scroller.offset, 0);
    expect(c.state, RefreshState.pullDownToRefresh);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(states, contains(RefreshState.pullDownCanceled));
    expect(c.offset, 0);
    scroller.dispose();
  });

  testWidgets('中间滚动不刷新，底部手动加载，与刷新互斥，末页后不再请求', (tester) async {
    final scroller = ScrollController(initialScrollOffset: 500);
    int loads = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          enableAutoLoadMore: false,
          onLoadMore: () {
            loads++;
          },
          child: list(count: 30, controller: scroller),
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.none);
    expect(scroller.offset, lessThan(500));
    scroller.jumpTo(scroller.position.maxScrollExtent);
    await tester.pump();
    await tester.drag(find.byType(ListView), const Offset(0, -280));
    await advance(tester);
    expect(c.isLoading, isTrue);
    expect(c.autoRefresh(), isFalse);
    expect(c.finishRefresh(), isFalse);
    expect(loads, 1);
    expect(c.finishLoadMoreWithNoMoreData(), isTrue);
    await advance(tester);
    expect(find.text('没有更多数据了'), findsOneWidget);
    await advance(tester, const Duration(milliseconds: 520));
    await tester.pumpAndSettle();
    expect(c.autoLoadMore(), isFalse);
    await tester.drag(find.byType(ListView), const Offset(0, -210));
    await tester.pumpAndSettle();
    expect(loads, 1);
    c.resetNoMoreData();
    expect(c.noMoreData, isFalse);
    scroller.dispose();
  });

  testWidgets('自动加载无需达到手动阈值，短列表策略可禁用', (tester) async {
    var calls = 0;
    Widget page(bool allow) => host(
      SmartRefreshLayout(
        controller: c,
        enableLoadMoreWhenContentNotFull: allow,
        onLoadMore: () {
          calls++;
        },
        child: list(),
      ),
    );
    await tester.pumpWidget(page(false));
    await tester.drag(find.byType(ListView), const Offset(0, -100));
    await advance(tester);
    expect(calls, 0);
    await tester.pumpWidget(page(true));
    await tester.drag(find.byType(ListView), const Offset(0, -55));
    await advance(tester);
    expect(calls, 1);
    expect(c.isLoading, isTrue);
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
  });

  testWidgets('取消未完成请求后旧 Future 不会结束新的刷新，卸载后也不会回调', (tester) async {
    final requests = [Completer<void>(), Completer<void>()];
    int calls = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          reboundDuration: Duration.zero,
          onRefresh: () => requests[calls++].future,
          child: list(),
        ),
      ),
    );
    expect(c.autoRefresh(), isTrue);
    expect(c.closeHeaderOrFooter(), isTrue);
    expect(c.autoRefresh(), isTrue);
    requests.first.complete();
    await advance(tester);
    expect(c.isRefreshing, isTrue);
    await tester.pumpWidget(const SizedBox());
    requests.last.complete();
    await advance(tester);
    expect(c.isAttached, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('异步异常进入失败状态，成功刷新恢复分页', (tester) async {
    Object? error;
    var success = false;
    c.setNoMoreData(true);
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          reboundDuration: Duration.zero,
          onRefresh: () async {
            if (!success) throw StateError('offline');
          },
          onError: (e, _) => error = e,
          child: list(),
        ),
      ),
    );
    c.autoRefresh();
    await tester.pump();
    expect(error, isA<StateError>());
    expect(find.text('刷新失败'), findsOneWidget);
    expect(c.noMoreData, isTrue);
    await advance(tester, const Duration(milliseconds: 520));
    success = true;
    c.autoRefresh();
    await advance(tester);
    expect(c.noMoreData, isFalse);
    await advance(tester, const Duration(milliseconds: 520));
  });

  testWidgets('手势进入二楼，底部上划关闭，可拦截进入', (tester) async {
    var enter = true;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          header: TwoLevelHeader(
            onTwoLevel: () => enter,
            floorDuration: rebound,
            child: const Center(child: Text('二楼内容')),
          ),
          child: list(),
        ),
      ),
    );
    await tester.dragFrom(const Offset(100, 20), const Offset(0, 510));
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.twoLevel);
    expect(find.text('二楼内容'), findsOneWidget);
    await tester.dragFrom(const Offset(300, 575), const Offset(0, -360));
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.none);
    enter = false;
    expect(c.openTwoLevel(), isFalse);
    await tester.pumpAndSettle();
    expect(c.offset, 0);
  });

  testWidgets('虚拟头和纯滚动只回弹，支持普通非滚动内容', (tester) async {
    for (final pure in [false, true]) {
      await tester.pumpWidget(
        host(
          SmartRefreshLayout(
            controller: c,
            enablePureScrollMode: pure,
            header: const FalsifyHeader(),
            onRefresh: () => fail('虚拟头不应发起请求'),
            child: const Center(child: Text('空页面')),
          ),
        ),
      );
      final gesture = await tester.startGesture(const Offset(180, 60));
      await gesture.moveBy(const Offset(0, 310));
      expect(c.offset, greaterThan(100));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(c.state, RefreshState.none);
      expect(c.offset, 0);
    }
  });

  testWidgets('显式 BouncingScrollPhysics 也能触发刷新', (tester) async {
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onRefresh: () {},
          child: list(physics: const BouncingScrollPhysics()),
        ),
      ),
    );
    await tester.dragFrom(const Offset(180, 40), const Offset(0, 400));
    await advance(tester);
    expect(c.isRefreshing, isTrue);
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
  });

  testWidgets('提前结束自动展开，延迟或动画完成后均不触发回调', (tester) async {
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onRefresh: () => fail('已取消刷新'),
          onLoadMore: () => fail('已取消加载'),
          child: list(),
        ),
      ),
    );
    c.autoRefresh(delay: const Duration(milliseconds: 300));
    expect(c.finishLoadMore(), isFalse);
    expect(c.finishRefresh(), isTrue);
    await advance(tester);
    c.autoLoadMore();
    await advance(tester, const Duration(milliseconds: 120));
    expect(c.finishLoadMore(), isTrue);
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.none);
    expect(c.offset, 0);
  });

  testWidgets('多指拖动最后一根手指释放时才触发', (tester) async {
    var count = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          onRefresh: () {
            count++;
          },
          child: list(),
        ),
      ),
    );
    final first = await tester.startGesture(const Offset(90, 40), pointer: 1);
    await first.moveBy(const Offset(0, 24));
    await first.moveBy(const Offset(0, 270));
    final second = await tester.startGesture(const Offset(110, 300), pointer: 2);
    await first.up();
    await advance(tester);
    expect(count, 0);
    await second.up();
    await advance(tester);
    expect(count, 1);
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
  });

  testWidgets('互动指示器接收独立手势，保持刷新任务', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        SmartRefreshLayout(
          controller: c,
          header: CustomRefreshComponent(
            interactive: true,
            builder: (_, m) => GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const Center(child: Text('互动')),
            ),
          ),
          child: list(),
        ),
      ),
    );
    c.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    await tester.tap(find.text('互动'));
    expect(taps, 1);
    expect(c.isRefreshing, isTrue);
    c.closeHeaderOrFooter();
    await tester.pumpAndSettle();
  });

  testWidgets('延迟自动打开可取消，纯动画不派发回调', (tester) async {
    await tester.pumpWidget(
      host(SmartRefreshLayout(controller: c, onRefresh: () => fail('不应触发'), child: list())),
    );
    expect(c.autoRefresh(delay: const Duration(seconds: 2)), isTrue);
    expect(c.autoRefresh(), isFalse);
    c.closeHeaderOrFooter();
    await advance(tester, const Duration(seconds: 3));
    expect(c.state, RefreshState.none);
    c.autoRefreshAnimationOnly();
    await advance(tester);
    await advance(tester);
    expect(c.isRefreshing, isTrue);
    c.finishRefresh(success: false);
    await advance(tester, const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    expect(c.state, RefreshState.none);
  });
}
