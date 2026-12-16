part of 'app.dart';

/// 演示数据在内存中分页。每个 Tab 拥有独立的数据和控制器。
class _FeedModel extends ChangeNotifier {
  _FeedModel(this.sample)
    : count = switch (sample.mode) {
        _Scene.empty => 0,
        _Scene.short => 2,
        _ => 18,
      };

  final _Sample sample;
  final controller = RefreshController();
  int count;
  int version = 0;
  bool _failed = false;
  bool _disposed = false;
  int _request = 0;

  Future<void> refresh() async {
    final id = ++_request;
    await Future<void>.delayed(
      Duration(
        milliseconds: sample.header?.interactive == true
            ? 8000
            : sample.mode == _Scene.style
            ? 1900
            : 800,
      ),
    );
    if (_disposed || id != _request) return;
    if (!_failed && sample.mode == _Scene.error) {
      _failed = true;
      throw StateError('模拟请求失败，请再次下拉');
    }
    count = sample.mode == _Scene.short ? 2 : 18;
    version++;
    notifyListeners();
  }

  Future<void> load() async {
    final id = ++_request;
    await Future<void>.delayed(const Duration(milliseconds: 1000));
    if (_disposed || id != _request) return;
    count += 9;
    if (sample.mode == _Scene.lastPage || count >= 45) {
      controller.finishLoadMoreWithNoMoreData();
    }
    notifyListeners();
  }

  void close() {
    _request++;
    controller.closeHeaderOrFooter();
  }

  @override
  void dispose() {
    _disposed = true;
    controller.dispose();
    super.dispose();
  }
}

class _Playground extends StatefulWidget {
  const _Playground({required this.sample});
  final _Sample sample;
  @override
  State<_Playground> createState() => _PlaygroundState();
}

class _PlaygroundState extends State<_Playground> {
  late final List<_FeedModel> _models;
  late final PageController _pages;
  int _tab = 0;
  bool _allow = false;
  SpinnerStyle _style = SpinnerStyle.translate;
  _Sample get sample => widget.sample;
  _Scene get mode => sample.mode;
  bool get horizontal => mode == _Scene.horizontal;
  bool get footerOnly => sample.footer != null && sample.header == null;
  RefreshController get controller => _models[_tab].controller;

  @override
  void initState() {
    super.initState();
    _models = List.generate(mode == _Scene.tabs ? 3 : 1, (_) => _FeedModel(sample));
    _pages = PageController();
    if (mode == _Scene.style || mode == _Scene.error || mode == _Scene.auto) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _run();
      });
    }
  }

  void _run() {
    if (footerOnly) {
      controller.autoLoadMore();
    } else {
      controller.autoRefresh();
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    for (final model in _models) {
      model.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(sample.name),
      actions: [
        if (mode != _Scene.bounce && mode != _Scene.falsify)
          IconButton(tooltip: '立即演示', icon: const Icon(Icons.replay_rounded), onPressed: _run),
        const SizedBox(width: 6),
      ],
    ),
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _options(),
          Expanded(
            child: mode == _Scene.tabs
                ? PageView.builder(
                    controller: _pages,
                    itemCount: _models.length,
                    onPageChanged: (page) => setState(() => _tab = page),
                    itemBuilder: (_, index) => _page(index),
                  )
                : _page(0),
          ),
          _Meter(controller: controller),
        ],
      ),
    ),
  );

  Widget _options() {
    if (mode == _Scene.tabs) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('推荐')),
              ButtonSegment(value: 1, label: Text('最新')),
              ButtonSegment(value: 2, label: Text('收藏')),
            ],
            selected: {_tab},
            onSelectionChanged: (choice) => _pages.jumpToPage(choice.first),
          ),
        ),
      );
    }
    if (mode == _Scene.short || mode == _Scene.boundary) {
      return SwitchListTile(
        title: Text(mode == _Scene.short ? '不满一屏也能上拉' : '允许下拉刷新'),
        value: _allow,
        onChanged: (v) => setState(() => _allow = v),
      );
    }
    if (mode == _Scene.layout) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: DropdownButton<SpinnerStyle>(
          isExpanded: true,
          value: _style,
          items: [
            for (final style in SpinnerStyle.values)
              DropdownMenuItem(value: style, child: Text(style.name)),
          ],
          onChanged: (style) => setState(() => _style = style!),
        ),
      );
    }
    if (mode == _Scene.auto) {
      return Wrap(
        alignment: WrapAlignment.center,
        children: [
          TextButton(onPressed: controller.autoRefresh, child: const Text('刷新')),
          TextButton(onPressed: controller.autoLoadMore, child: const Text('加载')),
          TextButton(onPressed: controller.autoRefreshAnimationOnly, child: const Text('仅动画')),
          TextButton(onPressed: _models[_tab].close, child: const Text('结束')),
        ],
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 18, 14),
      child: Text(sample.note, style: const TextStyle(fontSize: 14, color: _muted)),
    );
  }

  RefreshComponent get _header {
    if (mode == _Scene.layout) {
      return ClassicsHeader(
        spinnerStyle: _style,
        primaryColor: const Color(0xffd5f6ef),
        accentColor: _teal,
      );
    }
    if (mode == _Scene.custom) {
      return CustomRefreshComponent(
        spinnerStyle: SpinnerStyle.fixedBehind,
        finishDuration: const Duration(milliseconds: 450),
        builder: (_, m) => ColoredBox(
          color: _ink,
          child: Center(
            child: Text(
              m.isFinishing
                  ? '数据已更新'
                  : m.isRunning
                  ? '同步中…'
                  : m.isArmed
                  ? '松手同步'
                  : '已拉动 ${(m.percent * 100).round()}%',
              style: const TextStyle(color: Colors.white, fontSize: 17),
            ),
          ),
        ),
      );
    }
    return sample.header ?? const ClassicsHeader();
  }

  Widget _page(int index) {
    final model = _models[index];
    return SmartRefreshLayout(
      key: ValueKey<int>(index),
      controller: model.controller,
      header: _header,
      footer: sample.footer ?? const ClassicsFooter(),
      headerHeight: sample.height,
      scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
      reverse: mode == _Scene.reverse,
      enableAutoLoadMore: mode != _Scene.manual && mode != _Scene.swap,
      enableLoadMoreWhenContentNotFull: mode != _Scene.short || _allow,
      enableFooterFollowWhenNoMoreData: mode == _Scene.lastPage,
      enablePureScrollMode: mode == _Scene.bounce,
      enableLoadMore: true,
      scrollBoundaryDecider: (_, top) => top ? mode != _Scene.boundary || _allow : model.count > 0,
      fixedHeader: mode == _Scene.fixed
          ? const ColoredBox(
              color: _teal,
              child: SizedBox(
                height: 46,
                width: double.infinity,
                child: Center(
                  child: Text('固定工具条', style: TextStyle(color: Colors.white)),
                ),
              ),
            )
          : null,
      headerInsetStart: mode == _Scene.fixed ? 46 : 0,
      onRefresh: model.refresh,
      onLoadMore: model.load,
      onError: (error, _) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('模拟请求失败，请再次下拉'), duration: Duration(seconds: 2)),
        );
      },
      child: ColoredBox(
        color: Colors.white,
        child: ListenableBuilder(listenable: model, builder: (_, _) => _content(model, index)),
      ),
    );
  }

  Widget _content(_FeedModel model, int tab) {
    if (model.count == 0) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, color: _teal, size: 54),
            SizedBox(height: 14),
            Text('暂无数据，下拉试试', style: TextStyle(color: _muted, fontSize: 16)),
          ],
        ),
      );
    }
    if (mode == _Scene.grid) {
      return GridView.builder(
        padding: const EdgeInsets.all(12),
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 250,
          childAspectRatio: 1.2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: model.count,
        itemBuilder: (_, i) => ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: CustomPaint(
            painter: _Valley(i + model.version),
            child: Align(
              alignment: const Alignment(-.8, -.8),
              child: Text(
                'No. ${i + 1}',
                style: const TextStyle(color: _ink, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ),
      );
    }
    Widget tile(BuildContext context, int i) {
      final id = (i + 1).toString().padLeft(2, '0');
      final theme = (i + tab + model.version) % 3;
      final name = const ['青山湖', '落日谷', '远山湾'][theme];
      if (horizontal) {
        return Padding(
          padding: const EdgeInsets.all(10),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: CustomPaint(
              painter: _Valley(theme),
              child: Center(
                child: Text('$name  $id', style: const TextStyle(fontSize: 22, color: _ink)),
              ),
            ),
          ),
        );
      }
      return ListTile(
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: CustomPaint(painter: _Valley(theme), size: const Size(66, 48)),
        ),
        title: Text(
          '$name  ·  $id',
          style: const TextStyle(color: _ink, fontWeight: FontWeight.w600),
        ),
        subtitle: Text('第 ${i < 18 ? 1 : 2 + (i - 18) ~/ 9} 页   ·   已刷新 ${model.version} 次'),
      );
    }

    if (mode == _Scene.nested) {
      return NestedScrollView(
        headerSliverBuilder: (_, _) => [
          SliverAppBar(
            automaticallyImplyLeading: false,
            pinned: true,
            expandedHeight: 174,
            flexibleSpace: FlexibleSpaceBar(
              title: const Text(
                '湖畔日记',
                style: TextStyle(color: _ink, fontWeight: FontWeight.w600, fontSize: 15),
              ),
              background: CustomPaint(painter: _Valley(model.version)),
            ),
          ),
        ],
        body: ListView.builder(itemCount: model.count, itemBuilder: tile),
      );
    }
    return ListView.builder(
      key: PageStorageKey<int>(tab),
      padding: EdgeInsets.only(top: mode == _Scene.fixed ? 46 : 0),
      scrollDirection: horizontal ? Axis.horizontal : Axis.vertical,
      reverse: mode == _Scene.reverse,
      itemExtent: horizontal ? 240 : 74,
      itemCount: model.count,
      itemBuilder: tile,
    );
  }
}

class _Meter extends StatelessWidget {
  const _Meter({required this.controller});
  final RefreshController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (_, _) {
      final label = controller.noMoreData && controller.state == RefreshState.none
          ? '没有更多数据'
          : controller.state.name;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        color: _ink,
        child: Row(
          children: [
            const Icon(Icons.monitor_heart_outlined, size: 20, color: Color(0xff7de5c8)),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
            Text(
              '${controller.offset.toStringAsFixed(1)} dp',
              style: const TextStyle(color: Color(0xffa3dfd5), fontSize: 13),
            ),
          ],
        ),
      );
    },
  );
}
