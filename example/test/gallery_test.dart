import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_smart_refresh_widget_example/demo/app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _gallery(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(375, 812);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const SmartRefreshDemo());
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 450));
}

Future<void> _dispose(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
  expect(tester.takeException(), isNull);
}

void main() {
  testWidgets('首页支持下拉刷新和进入二楼，按钮可关闭', (tester) async {
    await _gallery(tester);
    expect(find.text('SmartRefreshLayout'), findsOneWidget);
    await tester.dragFrom(const Offset(200, 100), const Offset(0, 248));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.text('正在刷新…'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(milliseconds: 550));
    await tester.pumpAndSettle();
    final controller = tester
        .widget<SmartRefreshLayout>(find.byType(SmartRefreshLayout))
        .controller!;
    expect(controller.state, RefreshState.none);
    await tester.tap(find.text('下拉进入二楼'));
    await tester.pumpAndSettle();
    await tester.pump();
    expect(controller.state, RefreshState.twoLevel);
    expect(find.text('第二层'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭二楼'));
    await tester.pumpAndSettle();
    expect(find.text('第二层'), findsNothing);
    await _dispose(tester);
  });

  testWidgets('样式页渲染所有预览，打开雷达并结束请求', (tester) async {
    await _gallery(tester);
    await _select(tester, '样式');
    expect(find.text('Classics'), findsOneWidget);
    await _select(tester, 'BezierRadar');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('refreshing'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    await tester.drag(find.byType(GridView), const Offset(0, -530));
    await tester.pump();
    expect(find.text('StoreHouse'), findsOneWidget);
    await _dispose(tester);
  });

  for (final item in ['基础列表', '图片网格', '空数据页面', '嵌套滚动', '多页切换', '横向刷新']) {
    testWidgets('实战 · $item', (tester) async {
      await _gallery(tester);
      await tester.ensureVisible(find.text(item));
      await tester.pumpAndSettle();
      await _select(tester, item);
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(AppBar), matching: find.text(item)), findsOneWidget);
      if (item == '多页切换') await _select(tester, '最新');
      await tester.dragFrom(
        const Offset(50, 185),
        item == '横向刷新' ? const Offset(300, 0) : const Offset(0, 320),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('refreshing'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      if (item != '图片网格' && item != '横向刷新') {
        expect(find.textContaining('已刷新 1 次'), findsWidgets);
      }
      if (item == '空数据页面') expect(find.textContaining('暂无数据'), findsNothing);
      await _dispose(tester);
    });
  }

  testWidgets('用法 · 仅动画与取消', (tester) async {
    await _gallery(tester);
    await _select(tester, '用法');
    await _select(tester, '控制器操作');
    await _select(tester, '结束');
    await tester.pumpAndSettle();
    await _select(tester, '仅动画');
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.text(RefreshState.refreshing.name), findsOneWidget);
    await _select(tester, '结束');
    await tester.pumpAndSettle();
    expect(find.text('none'), findsOneWidget);
    await _dispose(tester);
  });
}
