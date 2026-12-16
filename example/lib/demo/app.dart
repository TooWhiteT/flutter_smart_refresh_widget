import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:material_ui/material_ui.dart';

part 'gallery.dart';
part 'landscape.dart';
part 'playground.dart';

const _ink = Color(0xff142f36);
const _teal = Color(0xff006d68);
const _muted = Color(0xff64757b);
const _paper = Color(0xfff4f7f7);
const _line = Color(0xffe4ebeb);

class _DragBehavior extends MaterialScrollBehavior {
  const _DragBehavior();
  @override
  Set<PointerDeviceKind> get dragDevices => PointerDeviceKind.values.toSet();
}

/// 展示刷新容器、指示器和调用方式的独立示例应用。
///
/// 示例数据在本地生成，运行时无需配置业务接口。
class SmartRefreshDemo extends StatelessWidget {
  /// 创建包含实战页面、样式预览和调用示例的应用。
  const SmartRefreshDemo({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'SmartRefreshLayout',
    scrollBehavior: const _DragBehavior(),
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: _teal, primary: _teal, surface: Colors.white),
      scaffoldBackgroundColor: _paper,
      dividerTheme: const DividerThemeData(color: _line, thickness: 1, space: 1),
      appBarTheme: const AppBarThemeData(
        backgroundColor: _paper,
        foregroundColor: _ink,
        centerTitle: false,
        scrolledUnderElevation: 0,
        titleSpacing: 20,
        titleTextStyle: TextStyle(
          color: _ink,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -.65,
        ),
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: Color(0xffc6f1e9),
        height: 68,
      ),
    ),
    home: const _Home(),
  );
}

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  final _controller = RefreshController();
  final _pages = PageController();
  int _tab = 0;
  int _season = 0;

  @override
  void dispose() {
    _controller.dispose();
    _pages.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await Future<void>.delayed(const Duration(milliseconds: 850));
    if (mounted) setState(() => _season = (_season + 1) % 3);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(const ['SmartRefreshLayout', '刷新样式', '用法示例'][_tab]),
      actions: [
        if (_tab == 0)
          IconButton(
            tooltip: '刷新首页',
            icon: const Icon(Icons.refresh_rounded, color: _teal),
            onPressed: () => _controller.autoRefresh(),
          ),
        const SizedBox(width: 8),
      ],
    ),
    body: SafeArea(
      top: false,
      bottom: false,
      child: PageView(
        controller: _pages,
        onPageChanged: (index) => setState(() => _tab = index),
        children: [
          SmartRefreshLayout(
            controller: _controller,
            onRefresh: _refresh,
            headerHeight: 76,
            header: TwoLevelHeader(
              header: const ClassicsHeader(primaryColor: _paper),
              child: _SecondFloor(controller: _controller, season: _season),
            ),
            child: ColoredBox(
              color: _paper,
              child: ListView(
                key: const PageStorageKey<String>('practice'),
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                children: [
                  _Centered(
                    child: _Banner(season: _season, open: _controller.openTwoLevel),
                  ),
                  const _Centered(child: _Section('实战场景')),
                  const _Centered(child: _Menu(items: _practice)),
                ],
              ),
            ),
          ),
          const _Styles(),
          ListView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
            children: const [
              _Centered(child: _Section('触发与结束')),
              _Centered(child: _Menu(items: _controls)),
              _Centered(child: _Section('布局与边界')),
              _Centered(child: _Menu(items: _layouts)),
            ],
          ),
        ],
      ),
    ),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _line)),
      ),
      child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => _pages.jumpToPage(index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.layers_outlined),
            selectedIcon: Icon(Icons.layers_rounded, color: _teal),
            label: '实战',
          ),
          NavigationDestination(
            icon: Icon(Icons.palette_outlined),
            selectedIcon: Icon(Icons.palette_rounded, color: _teal),
            label: '样式',
          ),
          NavigationDestination(icon: Icon(Icons.tune_rounded), label: '用法'),
        ],
      ),
    ),
  );
}

class _Centered extends StatelessWidget {
  const _Centered({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 760),
      child: SizedBox(width: double.infinity, child: child),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(3, 22, 0, 12),
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: _ink),
    ),
  );
}
