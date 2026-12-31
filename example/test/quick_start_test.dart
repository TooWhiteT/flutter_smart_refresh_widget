import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:flutter_test/flutter_test.dart';

import '../main.dart' as example;

void main() {
  testWidgets('快速上手 · 滑到底部追加两页，末页停止加载，下拉刷新后恢复', (tester) async {
    example.main();
    await tester.pumpAndSettle();
    final list = find.byType(ListView);
    final controller = tester
        .widget<SmartRefreshLayout>(find.byType(SmartRefreshLayout))
        .controller!;
    final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
    int? messageCount() => tester.widget<ListView>(list).childrenDelegate.estimatedChildCount;
    expect(find.text('Message 1'), findsOneWidget);
    expect(messageCount(), 20);

    Future<void> finishRequest() async {
      await tester.pump(const Duration(milliseconds: 800));
      // The completion label stays visible for 500 ms without scheduling frames.
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(controller.state, RefreshState.none);
    }

    for (final end in [30, 40]) {
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      await tester.drag(list, const Offset(0, -200));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(controller.isLoading, isTrue);
      expect(find.text('Loading…'), findsOneWidget);
      await finishRequest();
      expect(messageCount(), end);
      expect(controller.noMoreData, end == 40);
    }
    expect(controller.autoLoadMore(), isFalse);

    position.jumpTo(0);
    await tester.pump();
    await tester.drag(list, const Offset(0, 320));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Refreshing…'), findsOneWidget);
    await finishRequest();
    expect(controller.noMoreData, isFalse);
    expect(find.text('Message 1'), findsOneWidget);
    expect(messageCount(), 20);
  });
}
