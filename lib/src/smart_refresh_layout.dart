part of '../flutter_smart_refresh_widget.dart';

/// 为滚动内容或普通组件添加刷新、分页和可选的二楼交互。
///
/// 把 [ListView]、[GridView] 或 [CustomScrollView] 传给 [child]。
/// 短列表也能下拉。容器需要有限的布局空间，在 [Column] 中可用 [Expanded] 包裹。
/// 当内容支持横向或反向滚动时，请让 [scrollDirection] 和 [reverse] 与列表一致。
///
/// ## 异步刷新
///
/// 返回的 [Future] 完成后容器自动收起。同步派发事件的页面应使用 [controller]
/// 手动结束任务。刷新、加载和二楼互斥，同一时刻只能执行一个操作。
///
/// {@example /test/api_examples_test.dart#basic}
///
/// ## 分页与末页
///
/// 传入 [onLoadMore] 默认开启自动触底加载。需要松手确认时，将 [enableAutoLoadMore]
/// 设为 `false`。收到最后一页后调用 [RefreshController.finishLoadMoreWithNoMoreData]。
///
/// {@example /test/api_examples_test.dart#pagination}
///
/// ## 距离和方向
///
/// 本文档中的头部对应滚动起点，尾部对应终点。尺寸均为逻辑像素。
/// [headerTriggerRate]、[footerTriggerRate]、[headerMaxDragRate]、
/// [footerMaxDragRate] 小于 `10` 时按该端高度的倍率计算，达到 `10` 时改用绝对距离。
/// 例如头高为 `100` 时，触发参数 `1.2` 和 `120` 都表示拉出 `120`。
class SmartRefreshLayout extends StatefulWidget {
  /// 创建刷新容器，将 [child] 作为可滚动或可拖动的内容。
  ///
  /// 仅需下拉刷新时配置 [onRefresh] 即可。使用 [controller] 从外部发起或结束操作，
  /// 用 [header] 和 [footer] 替换指示器。配置触发距离时请给手势留出超过阈值的空间，
  /// 使最大位移大于所需的触发距离。
  const SmartRefreshLayout({
    super.key,
    required this.child,
    this.controller,
    this.header,
    this.footer,
    this.onRefresh,
    this.onLoadMore,
    this.onError,
    this.onStateChanged,
    this.onMoving,
    this.scrollBoundaryDecider,
    this.notificationPredicate,
    this.enableRefresh = true,
    this.enableLoadMore,
    this.enableAutoLoadMore = true,
    this.enableScrollContentWhenLoaded = true,
    this.enableScrollContentWhenRefreshed = true,
    this.enableLoadMoreWhenContentNotFull = true,
    this.enableOverScrollBounce = true,
    this.enableOverScrollDrag = false,
    this.enablePureScrollMode = false,
    this.enableNestedScroll = true,
    this.enableFooterFollowWhenNoMoreData = false,
    this.enableHeaderTranslationContent,
    this.enableFooterTranslationContent,
    this.enableClipHeaderWhenFixedBehind = true,
    this.enableClipFooterWhenFixedBehind = true,
    this.disableContentWhenRefresh = false,
    this.disableContentWhenLoading = false,
    this.headerHeight = 100,
    this.footerHeight = 60,
    this.headerInsetStart = 0,
    this.footerInsetStart = 0,
    this.dragRate = .5,
    this.headerMaxDragRate = 2.5,
    this.footerMaxDragRate = 2.5,
    this.headerTriggerRate = 1,
    this.footerTriggerRate = 1,
    this.reboundDuration = const Duration(milliseconds: 300),
    this.minimumLoadingDuration = const Duration(milliseconds: 300),
    this.reboundCurve = const ViscousFluidCurve(),
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.fixedHeader,
    this.fixedFooter,
  }) : assert(headerHeight > 0 && footerHeight > 0),
       assert(dragRate > 0 && dragRate <= 1),
       assert(headerMaxDragRate >= 1 && footerMaxDragRate >= 1),
       assert(headerTriggerRate > 0 && footerTriggerRate > 0);

  /// 承载业务内容的组件。
  ///
  /// 内容通常是一个可滚动列表，也可传入占位图等普通组件。
  /// 有多个滚动区域时可用 [notificationPredicate] 选择要响应的通知。
  final Widget child;

  /// 供外部发起刷新、完成任务和观察状态的控制器。
  ///
  /// 省略时由容器创建并释放。显式提供时由创建者调用 [RefreshController.dispose]，
  /// 同一个实例只能同时绑定一个容器。请在页面状态中持有，避免在每次构建时重新创建。
  final RefreshController? controller;

  /// 滚动起点处的刷新指示器。
  ///
  /// 优先使用此处传入的组件，其次取最近的 [SmartRefreshDefaults.header]，
  /// 最后回退到 [ClassicsHeader]。传入 [TwoLevelHeader] 可继续下拉打开二楼。
  final RefreshComponent? header;

  /// 滚动终点处的分页指示器。
  ///
  /// 省略时使用最近的 [SmartRefreshDefaults.footer]，再回退到 [ClassicsFooter]。
  /// 显式传入此参数默认会启用加载，仅配置全局样式不会自动打开分页。
  final RefreshComponent? footer;

  /// 触发刷新且头部回到停留位置后执行的业务回调。
  ///
  /// 异步函数应等待数据更新完成再返回，成功时自动结束并清除末页标记。
  /// 同步函数需要在收到结果后调用 [RefreshController.finishRefresh]。
  /// 若需要报告末页，可在返回前调用 [RefreshController.finishRefreshWithNoMoreData]。
  ///
  /// 同步抛错或返回的 [Future] 失败时显示失败状态并交给 [onError]。
  /// 若启用刷新但未传回调，普通刷新默认在进入刷新阶段约 3 秒后自动结束。
  final FutureOr<void> Function()? onRefresh;

  /// 加载下一页时执行的业务回调。
  ///
  /// 传入后默认启用分页。建议等待新数据追加完成再返回 [Future]，
  /// 同步回调则调用 [RefreshController.finishLoadMore] 报告结果。
  /// 到达末页时可调用 [RefreshController.finishLoadMoreWithNoMoreData]。
  ///
  /// 启用 [enableAutoLoadMore] 时可在松手前进入加载状态，业务回调会等待一个
  /// [reboundDuration]。已启用加载但未传回调时，普通加载默认在调用阶段约 2 秒后自动结束。
  final FutureOr<void> Function()? onLoadMore;

  /// 处理刷新或加载业务回调的异常及其堆栈的函数。
  ///
  /// 容器会先请求以失败状态结束当前任务，再调用此函数。
  /// 未提供时通过 [FlutterError.reportError] 报告。手动提交失败结果不会触发此回调。
  final void Function(Object error, StackTrace stackTrace)? onError;

  /// 主状态发生变化时接收旧状态和新状态的回调。
  ///
  /// 先传入切换前的 [RefreshState]，再传入当前状态。
  /// 适合记录状态或更新界面。请求数据应使用 [onRefresh] 和 [onLoadMore]，
  /// 因为仅播放动画时也会经过运行状态。
  final void Function(RefreshState oldState, RefreshState newState)? onStateChanged;

  /// 拖动或回弹产生位移时接收当前一端 [RefreshMetrics] 的回调。
  ///
  /// 同一状态可能多次触发。建议只更新依赖位移的局部界面，避免在这里请求数据或重建整张列表。
  /// [RefreshMetrics.offset] 为非负数，需要有符号的位移时读取 [RefreshController.offset]。
  final ValueChanged<RefreshMetrics>? onMoving;

  /// 在边缘拖动或惯性越界时判断是否允许该端交互的函数。
  ///
  /// 第一个参数是当前 [ScrollMetrics]，第二个参数为 `true` 表示刷新端，`false` 表示加载端。
  /// 返回 `false` 可阻止该方向的边缘操作。省略时遵循容器开关和内容长度限制。
  /// 此函数不限制 [RefreshController.autoRefresh] 等程序调用。
  final bool Function(ScrollMetrics position, bool isHeader)? scrollBoundaryDecider;

  /// 从与 [scrollDirection] 同轴的滚动通知中选择要响应的通知。
  ///
  /// 提供此函数时，以返回值取代 [enableNestedScroll] 的默认层级判断。
  /// 例如 `notificationPredicate: (n) => n.depth == 1` 只接收嵌套一层的通知。
  /// 返回 `false` 会忽略该条通知，通知仍可继续向外传递。
  final ScrollNotificationPredicate? notificationPredicate;

  /// 是否允许刷新端触发操作，默认为 `true`。
  ///
  /// 关闭后禁止普通刷新和打开二楼，包括控制器发起的操作。仅需禁用二楼中的普通刷新时，
  /// 可保留此项开启并关闭 [TwoLevelHeader.enableRefresh]。
  final bool enableRefresh;

  /// 是否允许加载下一页。
  ///
  /// 默认 `null`，此时显式提供 [onLoadMore] 或 [footer] 即开启。设为 `false` 可强制禁用。
  /// 当 [RefreshController.noMoreData] 为 `true` 时，即使启用也不能开始新的加载。
  final bool? enableLoadMore;

  /// 是否在底部拖动越界或惯性越界时自动开始加载，默认为 `true`。
  ///
  /// 需先启用 [enableLoadMore]。关闭后需上拉超过 [footerTriggerRate] 对应的距离并松手。
  /// 此开关不限制 [RefreshController.autoLoadMore]。
  final bool enableAutoLoadMore;

  /// 是否在分页尾部收起时同步向列表末端滚动，默认为 `true`。
  ///
  /// 追加数据后可露出新条目，距离受剩余滚动范围限制。列表正在滚动、触摸尚未结束
  /// 或找不到滚动位置时会跳过同步。需要保持原滚动偏移时设为 `false`。
  final bool enableScrollContentWhenLoaded;

  /// 是否在刷新头收起时同步向列表起点滚动，默认为 `true`。
  ///
  /// 最多移动当前头部位移对应的距离。列表已在起点时无需移动，正在交互的列表不会被强制滚动。
  final bool enableScrollContentWhenRefreshed;

  /// 是否允许内容不足一屏时通过边缘手势加载更多，默认为 `true`。
  ///
  /// 设为 `false` 时，未形成可滚动范围的内容不会通过越界触发加载。
  /// 仍可使用 [RefreshController.autoLoadMore] 主动补充数据。
  final bool enableLoadMoreWhenContentNotFull;

  /// 是否在惯性滚动越过边界时播放回弹，默认为 `true`。
  ///
  /// 关闭后仍可手动拖动刷新。若还需关闭惯性触底分页，请同时关闭 [enableAutoLoadMore]。
  final bool enableOverScrollBounce;

  /// 是否允许在对应功能关闭时继续拖动内容越界，默认为 `false`。
  ///
  /// 开启后可保留位移和回弹效果，不会因此开启被禁用的刷新或加载回调。
  final bool enableOverScrollDrag;

  /// 是否仅保留越界位移和回弹，默认为 `false`。
  ///
  /// 开启后隐藏刷新头与加载尾，并禁止刷新、加载及二楼操作。适合只需要弹性拖动的页面。
  final bool enablePureScrollMode;

  /// 是否接收更深层滚动区域的同轴通知，默认为 `true`。
  ///
  /// 设为 `false` 时默认仅处理深度为 `0` 的通知。传入 [notificationPredicate] 后由该函数决定。
  final bool enableNestedScroll;

  /// 是否在末页加载完成后将加载尾保留在内容末尾，默认为 `false`。
  ///
  /// 结束加载时已标记末页并且仍位于末端，尾部会保持在 [footerHeight]。
  /// 离开末端或通过 [RefreshController.resetNoMoreData] 清除末页标记后收起。
  final bool enableFooterFollowWhenNoMoreData;

  /// 刷新头展开时内容是否随之平移，默认 `null` 表示采用 [RefreshComponent.translateContent]。
  ///
  /// [SpinnerStyle.fixedBehind] 和 [TwoLevelHeader] 需要移开内容来露出后方组件，
  /// 这两种情况始终平移。
  final bool? enableHeaderTranslationContent;

  /// 加载尾展开时内容是否随之平移，默认 `null` 表示采用 [RefreshComponent.translateContent]。
  ///
  /// 设为 `false` 可让前景尾部覆盖列表。[SpinnerStyle.fixedBehind] 始终平移内容。
  final bool? enableFooterTranslationContent;

  /// 是否将后置刷新头裁剪到实际露出的区域，默认为 `true`。
  ///
  /// 仅对 [SpinnerStyle.fixedBehind] 生效。内容背景半透明时开启可避免未露出的部分透出。
  final bool enableClipHeaderWhenFixedBehind;

  /// 是否将后置加载尾裁剪到实际露出的区域，默认为 `true`。
  ///
  /// 仅对 [SpinnerStyle.fixedBehind] 生效。关闭后按尾部的固定尺寸绘制。
  final bool enableClipFooterWhenFixedBehind;

  /// 是否在 [RefreshState.refreshing] 期间屏蔽内容的指针交互，默认为 `false`。
  ///
  /// 可防止刷新时点击或滚动列表。允许交互的刷新头仍可接收手势。
  final bool disableContentWhenRefresh;

  /// 是否在 [RefreshState.loading] 期间屏蔽内容的指针交互，默认为 `false`。
  ///
  /// 开启后列表暂时无法点击或拖动，完成提示阶段恢复交互。
  final bool disableContentWhenLoading;

  /// 刷新头的基准尺寸及刷新时的停留距离，默认 `100` 逻辑像素，必须大于零。
  ///
  /// 横向滚动时沿水平方向计量。也是 [headerTriggerRate] 和 [headerMaxDragRate] 的倍率基准。
  final double headerHeight;

  /// 加载尾的基准尺寸及加载时的停留距离，默认 `60` 逻辑像素，必须大于零。
  ///
  /// 横向滚动时沿水平方向计量。也是 [footerTriggerRate] 和 [footerMaxDragRate] 的倍率基准。
  final double footerHeight;

  /// 刷新头相对于刷新端边缘的内移距离，默认 `0` 逻辑像素。
  ///
  /// 只调整指示器的位置，不改变内容的内边距或触发阈值。
  final double headerInsetStart;

  /// 加载尾相对于加载端边缘的内移距离，默认 `0` 逻辑像素。
  ///
  /// 可用来避开覆盖在列表末端的浮动控件，不改变触发距离。
  final double footerInsetStart;

  /// 手势位移进入阻尼计算时的比例，默认为 `0.5`，取值大于零且不超过 `1`。
  ///
  /// 数值越小，相同拖动距离产生的位移通常越小。实际位移还受阻尼和最大距离影响。
  final double dragRate;

  /// 刷新端最大拖动距离的设置值，默认为 `2.5`，必须大于等于 `1`。
  ///
  /// 小于 `10` 时乘以 [headerHeight]，否则直接使用逻辑像素。
  /// 启用二楼时应大于解析后的刷新触发距离乘以 [TwoLevelHeader.floorRate]。
  final double headerMaxDragRate;

  /// 加载端最大拖动距离的设置值，默认为 `2.5`，必须大于等于 `1`。
  ///
  /// 小于 `10` 时乘以 [footerHeight]，否则直接使用逻辑像素。请为手动加载留出越过阈值的距离。
  final double footerMaxDragRate;

  /// 普通下拉刷新阈值的设置值，默认为 `1`，必须大于零。
  ///
  /// 小于 `10` 时乘以 [headerHeight]，否则按逻辑像素计算。
  /// 普通头部需超过该距离再松手。[TwoLevelHeader] 会进一步按自身的倍率区分刷新和二楼。
  final double headerTriggerRate;

  /// 手动上拉加载阈值的设置值，默认为 `1`，必须大于零。
  ///
  /// 小于 `10` 时乘以 [footerHeight]，否则按逻辑像素计算。
  /// 关闭 [enableAutoLoadMore] 后需要超过该距离再松手。
  final double footerTriggerRate;

  /// 常规展开、停留回弹及收起动画的基准时长，默认 300 毫秒。
  ///
  /// 传入 [Duration.zero] 可跳过常规回弹。完成提示停留时间由 [RefreshComponent.onFinish] 决定，
  /// 二楼的开关动画另用 [TwoLevelHeader.floorDuration]。
  final Duration reboundDuration;

  /// 业务回调启动后到允许显示成功结果的最短时间，默认 300 毫秒。
  ///
  /// 适用于刷新和加载，可避免请求过快导致提示闪烁。失败结果不受此限制。
  /// 此时间与手动完成的延迟并行计算，不包含组件完成提示时长和收起动画。
  final Duration minimumLoadingDuration;

  /// 常规回弹及同步滚动使用的插值曲线，默认为 [ViscousFluidCurve]。
  ///
  /// 可传入 [Curves.easeOut] 等曲线调整手感。惯性越界的初始弹出由滚动速度决定。
  final Curve reboundCurve;

  /// 刷新和加载交互的主轴，默认为 [Axis.vertical]。
  ///
  /// 请与列表的滚动轴保持一致。横向使用 [Axis.horizontal]，指示器会随方向旋转。
  final Axis scrollDirection;

  /// 是否反转滚动起点和终点，默认为 `false`。
  ///
  /// 应与内部列表的同名设置一致。垂直反向列表的刷新端位于底部，
  /// 水平方向还会考虑 [Directionality]。
  final bool reverse;

  /// 覆盖在容器顶部居中的固定组件，例如工具栏。
  ///
  /// 不随内容平移，不占用列表布局空间，二楼完全展开时隐藏。请自行给列表预留需要的空间。
  final Widget? fixedHeader;

  /// 覆盖在容器底部居中的固定组件，例如操作栏。
  ///
  /// 与 [footer] 分开布局，不随内容平移，二楼完全展开时隐藏。
  final Widget? fixedFooter;

  @override
  State<SmartRefreshLayout> createState() => _SmartRefreshLayoutState();
}

class _SmartRefreshLayoutState extends State<SmartRefreshLayout> with TickerProviderStateMixin {
  late _RefreshEngine _engine;
  late ScrollBehavior _behavior;
  final _pointers = <int>{};
  RefreshComponent? _lastHeader;
  RefreshComponent? _lastFooter;
  double? _headerHeight;
  double? _footerHeight;
  double _nativeOffset = 0;
  ScrollableState? _source;

  bool get _vertical => widget.scrollDirection == Axis.vertical;
  bool get _reverse =>
      widget.reverse != (!_vertical && Directionality.of(context) == TextDirection.rtl);

  @override
  void initState() {
    super.initState();
    _attach();
  }

  void _attach() {
    _engine = _RefreshEngine(widget, widget.controller ?? RefreshController(), this)
      ..scrollContent = _scrollContent
      ..atEnd = () => _position?.extentAfter == 0 || _position == null;
    _lastHeader = _lastFooter = null;
  }

  void _detach(bool owned) {
    _engine.dispose();
    if (owned) _engine.controller.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _behavior = ScrollConfiguration.of(context).copyWith(
      overscroll: false,
      physics: _EdgePhysics(_consume, parent: const AlwaysScrollableScrollPhysics()),
    );
    _configure();
  }

  double _consume(ScrollMetrics position, double delta) =>
      mounted ? _engine.consume(position, delta) : delta;

  @override
  void didUpdateWidget(SmartRefreshLayout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _detach(oldWidget.controller == null);
      _attach();
    }
    _configure();
  }

  void _configure() {
    final defaults = SmartRefreshDefaults.maybeOf(context);
    final engine = _engine;
    engine.config = widget;
    engine.header = widget.header ?? defaults?.header ?? const ClassicsHeader();
    engine.footer = widget.footer ?? defaults?.footer ?? const ClassicsFooter();
    final top = engine.header != _lastHeader || widget.headerHeight != _headerHeight;
    final bottom = engine.footer != _lastFooter || widget.footerHeight != _footerHeight;
    if (top || bottom) {
      _headerHeight = widget.headerHeight;
      _footerHeight = widget.footerHeight;
      _lastHeader = engine.header;
      _lastFooter = engine.footer;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || engine != _engine) return;
        if (top) engine.header.onInitialized(engine.controller, engine.metrics(true));
        if (bottom) engine.footer.onInitialized(engine.controller, engine.metrics(false));
      });
    }
  }

  @override
  void dispose() {
    _detach(widget.controller == null);
    super.dispose();
  }

  void _track(PointerEvent event) {
    final size = context.size;
    if (size == null) return;
    final cross = _vertical
        ? event.localPosition.dx / size.width
        : event.localPosition.dy / size.height;
    _engine.cross = cross.clamp(0, 1);
  }

  void _end(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isEmpty) _engine.release(canceled: event is PointerCancelEvent);
  }

  ScrollPosition? get _position => _source?.mounted == true ? _source!.position : null;

  void _scrollContent(double delta) {
    final position = _position;
    if (position == null ||
        !position.hasContentDimensions ||
        _pointers.isNotEmpty ||
        position.isScrollingNotifier.value ||
        position.outOfRange) {
      return;
    }
    final pixels = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (pixels == position.pixels) return;
    if (widget.reboundDuration == Duration.zero) {
      position.jumpTo(pixels);
    } else {
      // 整段回弹使用一次滚动活动，可由新手势打断，避免逐帧 jumpTo。
      unawaited(
        position.animateTo(pixels, duration: widget.reboundDuration, curve: widget.reboundCurve),
      );
    }
  }

  bool _scroll(ScrollNotification n) {
    final m = n.metrics;
    if (m.axis != widget.scrollDirection ||
        !(widget.notificationPredicate?.call(n) ?? (widget.enableNestedScroll || n.depth == 0))) {
      return false;
    }
    if (n is OverscrollNotification || n is ScrollStartNotification || m.outOfRange) {
      final source = n.context;
      if (source != null) {
        if (source.findAncestorStateOfType<_SmartRefreshLayoutState>() != this) return false;
        _source = Scrollable.maybeOf(source, axis: widget.scrollDirection);
      }
    }
    if (n is OverscrollNotification) {
      if (n.dragDetails != null) {
        _engine.pull(-n.overscroll, m);
      } else if (_pointers.isEmpty) {
        _engine.fling(n.overscroll < 0, n.velocity, m);
      }
    } else if (n is ScrollUpdateNotification) {
      if (m.extentAfter > 0) _engine.hidePinnedFooter();
      // 显式使用 BouncingScrollPhysics 时，减去列表已经绘制的越界距离。
      final native = m.pixels.clamp(m.minScrollExtent, m.maxScrollExtent) - m.pixels;
      if (native != _nativeOffset) {
        final delta = native - _nativeOffset;
        _nativeOffset = native;
        if (n.dragDetails != null) {
          _engine.pull(delta, m);
        } else if (_pointers.isEmpty && native != 0 && native == delta) {
          _engine.fling(native > 0, 0, m);
        }
        if (mounted) _engine.nativeOffsetChanged();
      }
    } else if (n is ScrollEndNotification && _pointers.isEmpty) {
      _engine.release();
    }
    return false;
  }

  Widget _listen(Widget content) {
    // 内部 Scrollable 优先赢得手势。普通内容、空布局由外层接管。
    void drag(DragUpdateDetails details) {
      if (_engine.state == RefreshState.twoLevel) return;
      final delta = details.primaryDelta! * (_reverse ? -1 : 1);
      final metrics = FixedScrollMetrics(
        minScrollExtent: 0,
        maxScrollExtent: 0,
        pixels: 0,
        viewportDimension: _engine.viewport,
        axisDirection: _vertical ? AxisDirection.down : AxisDirection.right,
        devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      );
      _engine.pull(delta, metrics);
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        _pointers.add(e.pointer);
        _track(e);
      },
      onPointerMove: _track,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onVerticalDragUpdate: _vertical ? drag : null,
        onHorizontalDragUpdate: _vertical ? null : drag,
        onVerticalDragEnd: _vertical ? (_) => _engine.release() : null,
        onHorizontalDragEnd: _vertical ? null : (_) => _engine.release(),
        child: NotificationListener<ScrollNotification>(
          onNotification: _scroll,
          child: ScrollConfiguration(behavior: _behavior, child: content),
        ),
      ),
    );
  }

  Widget _indicator(bool top) {
    final engine = _engine;
    final component = engine.component(top);
    final m = engine.metrics(top);
    final style = component.spinnerStyle;
    final position = top ? widget.headerInsetStart : widget.footerInsetStart;
    final behind = style == SpinnerStyle.fixedBehind;
    final reveal =
        behind &&
        (top ? widget.enableClipHeaderWhenFixedBehind : widget.enableClipFooterWhenFixedBehind);
    final length = switch (style) {
      SpinnerStyle.matchLayout => engine.viewport,
      SpinnerStyle.scale => m.offset,
      SpinnerStyle.fixedBehind when reveal => math.max(m.height, m.offset),
      _ => m.height,
    };
    final start = top != _reverse;
    final isFloor = component is TwoLevelHeader;
    Widget view = Builder(builder: (context) => component.build(context, m));
    if (!_vertical) view = RotatedBox(quarterTurns: start == top ? -1 : 1, child: view);
    if (style == SpinnerStyle.translate) {
      final delta = (m.offset - m.height) * (start ? 1 : -1);
      view = Transform.translate(
        offset: _vertical ? Offset(0, delta) : Offset(delta, 0),
        child: view,
      );
    }
    if (reveal || isFloor) {
      view = ClipRect(clipper: _RevealClipper(m.offset, start, _vertical), child: view);
    }
    return Positioned(
      key: ValueKey<bool>(top),
      top: !_vertical
          ? 0
          : start
          ? position
          : null,
      bottom: !_vertical
          ? 0
          : !start
          ? position
          : null,
      left: _vertical
          ? 0
          : start
          ? position
          : null,
      right: _vertical
          ? 0
          : !start
          ? position
          : null,
      height: _vertical ? length : null,
      width: _vertical ? null : length,
      child: IgnorePointer(
        ignoring: engine.state != RefreshState.twoLevel && !(component.interactive && m.isRunning),
        child: view,
      ),
    );
  }

  Widget _floorHandle(TwoLevelHeader floor) {
    final fraction = floor.bottomPullUpToCloseRate;
    final sign = _reverse ? -1.0 : 1.0;
    void update(DragUpdateDetails details) => _engine.dragFloor(sign * details.primaryDelta!);
    void end(DragEndDetails details) => _engine.releaseFloor(sign * details.primaryVelocity!);
    return Align(
      alignment: _vertical
          ? (_reverse ? Alignment.topCenter : Alignment.bottomCenter)
          : (_reverse ? Alignment.centerLeft : Alignment.centerRight),
      child: FractionallySizedBox(
        heightFactor: _vertical ? fraction : 1,
        widthFactor: _vertical ? 1 : fraction,
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: _vertical ? update : null,
          onVerticalDragEnd: _vertical ? end : null,
          onHorizontalDragUpdate: !_vertical ? update : null,
          onHorizontalDragEnd: !_vertical ? end : null,
        ),
      ),
    );
  }

  Widget _layers(BuildContext context, Widget? content) {
    final e = _engine;
    final top = e.offset >= 0;
    final component = e.component(top);
    final behind =
        component.spinnerStyle == SpinnerStyle.fixedBehind || component is TwoLevelHeader;
    final translate =
        behind ||
        ((top ? widget.enableHeaderTranslationContent : widget.enableFooterTranslationContent) ??
            component.translateContent);
    final distance =
        ((translate || widget.enablePureScrollMode ? e.offset : 0) - _nativeOffset) *
        (_reverse ? -1 : 1);
    final visible =
        !widget.enablePureScrollMode &&
        (e.offset != 0 || e.state.isTwoLevel) &&
        (top ? widget.enableRefresh : e._canLoad);
    return ClipRect(
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (visible && behind) _indicator(top),
          IgnorePointer(
            key: const ValueKey<String>('content'),
            ignoring:
                e.state == RefreshState.twoLevel ||
                (widget.disableContentWhenRefresh && e.state == RefreshState.refreshing) ||
                (widget.disableContentWhenLoading && e.state == RefreshState.loading),
            child: Transform.translate(
              offset: _vertical ? Offset(0, distance) : Offset(distance, 0),
              child: content,
            ),
          ),
          if (visible && !behind) _indicator(top),
          if (e.state != RefreshState.twoLevel) ...[
            if (widget.fixedHeader != null)
              Align(alignment: Alignment.topCenter, child: widget.fixedHeader),
            if (widget.fixedFooter != null)
              Align(alignment: Alignment.bottomCenter, child: widget.fixedFooter),
          ],
          if (e.state == RefreshState.twoLevel && e.floor?.enablePullToCloseTwoLevel == true)
            _floorHandle(e.floor!),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    _engine.screen = _vertical ? size.height : size.width;
    return LayoutBuilder(
      builder: (context, constraints) {
        _engine.viewport = _vertical ? constraints.maxHeight : constraints.maxWidth;
        assert(_engine.viewport.isFinite, 'SmartRefreshLayout 需要有限的滚动区域，在 Column 中可用 Expanded 包裹。');
        return _listen(
          ListenableBuilder(
            listenable: _engine,
            builder: _layers,
            child: RepaintBoundary(child: widget.child),
          ),
        );
      },
    );
  }
}

class _RevealClipper extends CustomClipper<Rect> {
  const _RevealClipper(this.extent, this.start, this.vertical);
  final double extent;
  final bool start;
  final bool vertical;
  @override
  Rect getClip(Size size) => vertical
      ? Rect.fromLTWH(0, start ? 0 : size.height - extent, size.width, extent)
      : Rect.fromLTWH(start ? 0 : size.width - extent, 0, extent, size.height);
  @override
  bool shouldReclip(_RevealClipper oldClipper) =>
      extent != oldClipper.extent || start != oldClipper.start || vertical != oldClipper.vertical;
}
