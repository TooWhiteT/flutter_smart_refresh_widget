part of '../flutter_smart_refresh_widget.dart';

/// 定义刷新头或加载尾的外观、布局及生命周期回调。
///
/// 将实现传给 [SmartRefreshLayout.header] 或 [SmartRefreshLayout.footer]。
/// 只需要根据状态生成界面时，可直接使用 [CustomRefreshComponent]。
/// 需要对释放、动画启动或结束时机作出响应时，可继承本类。
///
/// 手动触发的典型顺序为 [onInitialized]、多次 [onMoving]、[onReleased]、
/// [onStartAnimator]、[onFinish]，随后回弹期间仍会收到位移通知。
/// [onStateChanged] 穿插在各阶段之间。自动触底加载可跳过 [onReleased]，
/// 取消手势或强制收起也可能跳过 [onFinish]。
///
/// 实例可能供多个容器共用。每个页面独立的动画和可变状态应由 [build] 返回的
/// [StatefulWidget] 管理，资源应在对应的 [State.dispose] 中释放。
abstract class RefreshComponent {
  /// 为子类配置布局、结束提示、内容平移和运行时交互。
  ///
  /// 默认使用 [SpinnerStyle.translate]，内容随指示器一起移动，结束时立即开始收起。
  const RefreshComponent({
    this.spinnerStyle = SpinnerStyle.translate,
    this.finishDuration = Duration.zero,
    this.translateContent = true,
    this.interactive = false,
  });

  /// 指示器的尺寸及层叠方式，默认 [SpinnerStyle.translate]。
  ///
  /// 选择 [SpinnerStyle.fixedBehind] 时，内容始终会移开以露出指示器。
  final SpinnerStyle spinnerStyle;

  /// 正常任务结束后，默认保留完成提示的时长。
  ///
  /// 默认 [Duration.zero]。此值由 [onFinish] 返回，不包含容器回弹所需的时间。
  final Duration finishDuration;

  /// 是否默认让业务内容跟随指示器平移，默认为 `true`。
  ///
  /// 容器可使用 [SmartRefreshLayout.enableHeaderTranslationContent] 或
  /// [SmartRefreshLayout.enableFooterTranslationContent] 覆盖此选项。后置布局始终平移内容。
  final bool translateContent;

  /// 指示器在对应刷新或加载运行期间是否接收指针事件，默认为 `false`。
  ///
  /// 开启后可以在组件中使用 [GestureDetector] 接收操作。全屏指示器应限制命中区域，
  /// 避免遮挡下方列表。
  final bool interactive;

  /// 在 [context] 中根据当前 [metrics] 构建指示器。
  ///
  /// 拖动、回弹和状态变化都可能多次构建。请将数据请求放在容器的业务回调中，
  /// 这里只负责界面。若同一组件用于两端，可用 [RefreshMetrics.isHeader] 区分方向。
  Widget build(BuildContext context, RefreshMetrics metrics);

  /// 在指示器绑定并完成本帧布局后传入 [controller] 和初始 [metrics]。
  ///
  /// 首次配置、组件被替换或该端基准尺寸发生变化时均可触发，初始化逻辑应允许重复执行。
  /// 控制器由容器或页面拥有，指示器无需释放它。
  void onInitialized(RefreshController controller, RefreshMetrics metrics) {}

  /// 当主状态从 [oldState] 切换到 [newState] 时通知组件。
  ///
  /// 刷新头和加载尾都会收到状态变化。可通过 [RefreshState.isHeader] 或
  /// [RefreshState.isFooter] 判断方向，并在 [RefreshState.none] 时复位临时状态。
  void onStateChanged(RefreshState oldState, RefreshState newState) {}

  /// 在当前一端发生位移时传入最新 [metrics]。
  ///
  /// 拖动和动画回弹均会调用。可按 [RefreshMetrics.isDragging] 区分跟手与自动运动，
  /// 避免执行耗时的同步操作。
  void onMoving(RefreshMetrics metrics) {}

  /// 在手动或程序触发得到确认、回到停留位置之前传入 [metrics]。
  ///
  /// 适合记录松手时的形变或启动释放动画。未过阈值的取消手势不会调用此方法，
  /// 自动触底加载也可直接进入 [onStartAnimator]。
  void onReleased(RefreshMetrics metrics) {}

  /// 在进入刷新或加载运行状态时传入 [metrics]，用于启动持续动画。
  ///
  /// 仅播放动画时同样会调用。业务数据应由 [SmartRefreshLayout.onRefresh] 或
  /// [SmartRefreshLayout.onLoadMore] 获取，以免重复请求。
  void onStartAnimator(RefreshMetrics metrics) {}

  /// 在正常刷新或加载结束时读取 [metrics]，返回开始收起前的等待时长。
  ///
  /// 默认返回 [finishDuration]。子类可根据 [RefreshMetrics.success] 和
  /// [RefreshMetrics.noMoreData] 调整提示和时长。返回 [Duration.zero] 可省略提示等待。
  /// 强制关闭时可能跳过此方法，请不要依赖它释放资源。
  Duration onFinish(RefreshMetrics metrics) => finishDuration;
}

/// 纯绘制组件没有可供屏幕阅读器读取的标题。仅随状态更新文本，不播报每一帧的进度。
abstract class _PaintedComponent extends RefreshComponent {
  const _PaintedComponent({
    super.spinnerStyle,
    super.finishDuration,
    super.translateContent,
    super.interactive,
  });

  @override
  Widget build(BuildContext context, RefreshMetrics metrics) {
    final strings =
        SmartRefreshDefaults.maybeOf(context)?.semanticsStrings ?? const RefreshStrings();
    return Semantics(
      container: true,
      liveRegion: true,
      label: strings._label(metrics),
      child: _buildVisual(context, metrics),
    );
  }

  Widget _buildVisual(BuildContext context, RefreshMetrics metrics);
}

/// 使用构建函数定制刷新头或加载尾。
///
/// [builder] 根据 [RefreshMetrics] 生成内容。下例中的组件可直接传给
/// [SmartRefreshLayout.header]。绘制型外观还应提供可供读屏软件识别的状态说明。
///
/// {@example /test/api_examples_test.dart#custom}
class CustomRefreshComponent extends RefreshComponent {
  /// 创建由 [builder] 渲染的指示器。
  ///
  /// 可用 [spinnerStyle] 调整位置和尺寸，用 [finishDuration] 设置完成提示时长，
  /// 用 [translateContent] 控制内容平移，用 [interactive] 接收运行期间的手势。
  const CustomRefreshComponent({
    required this.builder,
    super.spinnerStyle,
    super.finishDuration,
    super.translateContent,
    super.interactive,
  });

  /// 创建当前指示器界面的回调，依次接收构建上下文和该端的状态快照。
  ///
  /// 即使主状态没有变化，位移更新也可能重复调用。若需连续动画，可返回独立的有状态组件。
  final Widget Function(BuildContext context, RefreshMetrics metrics) builder;

  @override
  Widget build(BuildContext context, RefreshMetrics metrics) => builder(context, metrics);
}

/// 保留下拉和回弹但不发起刷新请求的透明头部。
///
/// 适用于通过 [SmartRefreshLayout.onMoving] 在容器外部绘制提示的页面。
/// 释放后直接收起，不进入持续刷新阶段。若仅需要隐藏外观但仍需请求数据，
/// 可改用返回 [SizedBox.shrink] 的 [CustomRefreshComponent]。
class FalsifyHeader extends RefreshComponent {
  /// 创建不绘制内容的头部，传给 [SmartRefreshLayout.header] 即可。
  const FalsifyHeader();
  @override
  Widget build(BuildContext context, RefreshMetrics metrics) => const SizedBox.shrink();
}

/// 保留上拉和回弹但不发起分页请求的透明尾部。
///
/// 用作 [SmartRefreshLayout.footer] 时跳过自动触底加载，手动释放后直接收起。
class FalsifyFooter extends FalsifyHeader {
  /// 创建不显示内容的加载尾，可与普通刷新头配合使用。
  const FalsifyFooter();
}

/// 在普通刷新之外提供继续下拉进入第二层内容的头部。
///
/// 将此组件作为 [SmartRefreshLayout.header]。默认情况下，下拉超过基础阈值时
/// 松手刷新，达到基础阈值的 `1.9` 倍时松手进入二楼。可通过 [onTwoLevel] 拦截。
/// 二楼打开后可拖动关闭区域，或调用 [RefreshController.finishTwoLevel] 返回列表。
///
/// {@example /test/api_examples_test.dart#floor}
class TwoLevelHeader extends RefreshComponent {
  /// 创建包含普通 [header] 和二楼 [child] 的双阶段头部。
  ///
  /// [floorRate] 必须大于 [refreshRate]，两者均为正倍率。请确保
  /// [SmartRefreshLayout.headerMaxDragRate] 对应的位移足够触发二楼。
  const TwoLevelHeader({
    required this.child,
    this.header = const ClassicsHeader(),
    this.onTwoLevel,
    this.floorRate = 1.9,
    this.refreshRate = 1,
    this.floorDuration = const Duration(milliseconds: 1000),
    this.bottomPullUpToCloseRate = 1 / 6,
    this.enablePullToCloseTwoLevel = true,
    this.enableTwoLevel = true,
    this.enableRefresh = true,
  }) : assert(floorRate > refreshRate && refreshRate > 0),
       assert(bottomPullUpToCloseRate >= 0 && bottomPullUpToCloseRate <= 1),
       super(spinnerStyle: SpinnerStyle.matchLayout);

  /// 二楼展开后覆盖整个容器的内容。
  ///
  /// 拖动过程中就可能构建此组件。需要在真正打开后执行的操作可监听 [RefreshState.twoLevel]。
  final Widget child;

  /// 普通下拉阶段使用的刷新头，默认 [ClassicsHeader]。
  ///
  /// 组件生命周期回调会转发给它。进入二楼时普通指示器逐渐淡出。
  final RefreshComponent header;

  /// 在确认进入二楼时同步判断是否放行的函数。
  ///
  /// 返回 `true` 或省略时开始展开，返回 `false` 时回弹关闭。
  /// 手势和 [RefreshController.openTwoLevel] 均会执行此判断。
  final bool Function()? onTwoLevel;

  /// 进入二楼所需的基础触发距离倍率，默认为 `1.9`。
  ///
  /// 实际阈值为 [RefreshMetrics.trigger] 乘以此值，达到或超过即可。
  /// 它始终按倍率计算，不适用容器的绝对像素规则。
  final double floorRate;

  /// 普通刷新所需的基础触发距离倍率，默认为 `1`。
  ///
  /// 拉出距离需超过 [RefreshMetrics.trigger] 乘以此值。启用二楼时，达到 [floorRate] 的条件优先。
  final double refreshRate;

  /// 二楼展开和关闭各自的动画时长，默认 1000 毫秒。
  ///
  /// 普通刷新仍由 [SmartRefreshLayout.reboundDuration] 控制回弹。
  final Duration floorDuration;

  /// 二楼关闭手势区域占主轴尺寸的比例，默认为 `1/6`，允许范围为 `0` 到 `1`。
  ///
  /// 标准竖向布局中从底部开始计算。此值决定可以从哪里开始拖动，
  /// 关闭所需的位移和速度由容器判断。
  final double bottomPullUpToCloseRate;

  /// 是否允许在二楼完全展开后拖动关闭，默认为 `true`。
  ///
  /// 关闭此功能时，建议在 [child] 中提供调用 [RefreshController.finishTwoLevel] 的返回按钮。
  final bool enablePullToCloseTwoLevel;

  /// 是否允许手势或控制器打开二楼，默认为 `true`。
  ///
  /// 关闭后可保留普通刷新。还需保证 [SmartRefreshLayout.enableRefresh] 已启用。
  final bool enableTwoLevel;

  /// 是否允许普通刷新，默认为 `true`。
  ///
  /// 设为 `false` 可只开放二楼。此时仍需保留外层 [SmartRefreshLayout.enableRefresh]。
  final bool enableRefresh;

  @override
  void onInitialized(RefreshController controller, RefreshMetrics metrics) =>
      header.onInitialized(controller, metrics);
  @override
  void onMoving(RefreshMetrics metrics) => header.onMoving(metrics);
  @override
  void onStateChanged(RefreshState oldState, RefreshState newState) =>
      header.onStateChanged(oldState, newState);
  @override
  void onReleased(RefreshMetrics metrics) => header.onReleased(metrics);
  @override
  void onStartAnimator(RefreshMetrics metrics) => header.onStartAnimator(metrics);
  @override
  Duration onFinish(RefreshMetrics metrics) => header.onFinish(metrics);

  @override
  Widget build(BuildContext context, RefreshMetrics metrics) {
    final showFloor = metrics.state.isTwoLevel && !metrics.isArmed;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        Positioned(
          top: metrics.offset - metrics.height,
          left: 0,
          right: 0,
          height: metrics.height,
          child: IgnorePointer(
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: showFloor ? 0 : 1,
              child: header.build(context, metrics),
            ),
          ),
        ),
      ],
    );
  }
}

/// 为子树中的刷新容器提供默认头部、尾部及读屏文案。
///
/// 放在应用根部或目标页面外层。每个容器优先使用自身参数，其次读取最近的默认配置，
/// 最后使用经典样式。单独配置 [footer] 不会自动开启后代容器的分页功能。
///
/// {@example /test/api_examples_test.dart#defaults}
class SmartRefreshDefaults extends InheritedWidget {
  /// 为 [child] 及其后代设置本层默认配置。
  ///
  /// [header] 和 [footer] 可以只设置一端。嵌套时读取最近一层配置，未设置的端回退到经典样式。
  const SmartRefreshDefaults({
    super.key,
    this.header,
    this.footer,
    this.semanticsStrings = const RefreshStrings(),
    required super.child,
  });

  /// 内置绘制型指示器的读屏文案，默认使用简体中文。
  ///
  /// 可传入 [RefreshStrings.english]。经典样式使用 [ClassicsHeader.strings]，自定义组件自行提供语义。
  final RefreshStrings semanticsStrings;

  /// 后代容器没有显式指定头部时采用的组件，省略时使用 [ClassicsHeader]。
  final RefreshComponent? header;

  /// 后代容器没有显式指定尾部时采用的组件，省略时使用 [ClassicsFooter]。
  ///
  /// 分页仍需配置 [SmartRefreshLayout.onLoadMore]、显式尾部或 [SmartRefreshLayout.enableLoadMore]。
  final RefreshComponent? footer;

  /// 查找 [context] 上方最近的默认配置，并注册对它的依赖。
  ///
  /// 没有匹配的祖先时返回 `null`。适合在构建期间或 [State.didChangeDependencies] 中调用。
  static SmartRefreshDefaults? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SmartRefreshDefaults>();

  @override
  bool updateShouldNotify(SmartRefreshDefaults oldWidget) =>
      oldWidget.header != header ||
      oldWidget.footer != footer ||
      oldWidget.semanticsStrings != semanticsStrings;
}
