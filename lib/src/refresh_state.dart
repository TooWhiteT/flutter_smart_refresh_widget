part of '../flutter_smart_refresh_widget.dart';

/// 刷新容器的主状态，可通过 [RefreshController.state] 读取。
///
/// 手动刷新通常依次经过 [pullDownToRefresh]、[releaseToRefresh]、
/// [refreshReleased]、[refreshing]、[refreshFinish] 和 [none]。
/// 触底自动加载可直接进入 [loading]，程序展开也会经过部分拖动状态。
///
/// 主状态表示当前任务阶段。判断用户是否仍在拖动请使用 [RefreshMetrics.isDragging]，
/// 判断最近一次任务的结果请在完成阶段读取 [RefreshMetrics.success]。
enum RefreshState {
  /// 当前没有正在执行的主任务。
  ///
  /// 末页提示可能仍然可见。程序刷新在延迟启动时也可暂时处于此状态。
  none(0),

  /// 刷新端正在展开，尚未进入松手触发状态。
  ///
  /// 在此阶段松手通常会取消并回弹。
  pullDownToRefresh(1),

  /// 加载端正在展开，尚未达到手动加载条件。
  ///
  /// 开启自动触底加载时可很快转入 [loading]。
  pullUpToLoad(-1),

  /// 本次下拉已取消，刷新头正在收起。
  ///
  /// 例如松手时未越过阈值，或指针序列被取消。
  pullDownCanceled(1),

  /// 本次上拉已取消，加载尾正在收起，未发起新一页请求。
  pullUpCanceled(-1),

  /// 刷新端已经越过阈值，正常松手将触发刷新。
  ///
  /// 松手前回拖到阈值以内可退回 [pullDownToRefresh]。
  releaseToRefresh(1),

  /// 加载端已经越过手动加载阈值，正常松手将触发分页。
  releaseToLoad(-1),

  /// 下拉距离已达到 [TwoLevelHeader.floorRate] 要求，松手将尝试进入二楼。
  releaseToTwoLevel(1),

  /// 已请求进入二楼，容器将判断是否允许进入并执行展开动画。
  ///
  /// 若 [TwoLevelHeader.onTwoLevel] 拒绝进入，则转入 [twoLevelFinish]。
  twoLevelReleased(1),

  /// 已确认刷新，头部正向停留位置回弹。
  ///
  /// 一般在回弹完成后进入 [refreshing]，此时业务回调尚未启动。
  refreshReleased(1),

  /// 已确认手动或程序加载，尾部正向停留位置回弹。
  ///
  /// 自动触底加载可以跳过此阶段。
  loadReleased(-1),

  /// 刷新头处于运行阶段。
  ///
  /// 仅动画模式也会进入该状态。正常任务可通过 [RefreshController.finishRefresh] 结束。
  refreshing(1),

  /// 加载尾处于运行阶段。
  ///
  /// 自动触底时此状态可早于业务回调。要结束并标记末页，请调用 [RefreshController.finishLoadMoreWithNoMoreData]。
  loading(-1),

  /// 二楼已经完全展开，可与 [TwoLevelHeader.child] 交互。
  ///
  /// 可通过关闭手势或 [RefreshController.finishTwoLevel] 返回列表。
  twoLevel(1),

  /// 刷新已进入完成提示或收起阶段。
  ///
  /// 正常提交的结果保存在 [RefreshMetrics.success]。强制关闭也可能进入此状态。
  refreshFinish(1),

  /// 加载已进入完成提示或收起阶段。
  ///
  /// 是否已到末页可由 [RefreshMetrics.noMoreData] 判断。
  loadFinish(-1),

  /// 二楼正在关闭，包括进入请求被拒绝后的回弹。
  twoLevelFinish(1);

  const RefreshState(this._direction);
  final int _direction;

  /// 是否属于刷新端，包括二楼相关状态。
  bool get isHeader => _direction > 0;

  /// 是否属于加载端，空闲状态返回 `false`。
  bool get isFooter => _direction < 0;

  /// 是否处于二楼的待释放、展开、显示或关闭阶段。
  bool get isTwoLevel =>
      this == releaseToTwoLevel ||
      this == twoLevelReleased ||
      this == twoLevel ||
      this == twoLevelFinish;

  /// 是否处于下拉、上拉或待松手触发的主状态。
  ///
  /// 程序展开也可能返回 `true`。需要判断实际拖动时请读取 [RefreshMetrics.isDragging]。
  bool get isDragging => this == pullDownToRefresh || this == pullUpToLoad || isReleaseToOpening;

  /// 是否已经达到刷新、加载或二楼的松手触发条件。
  bool get isReleaseToOpening =>
      this == releaseToRefresh || this == releaseToLoad || this == releaseToTwoLevel;

  /// 是否处于 [refreshing]、[loading] 或 [twoLevel]。
  ///
  /// 不包含向停留位置回弹的过渡阶段。
  bool get isOpening => this == refreshing || this == loading || this == twoLevel;

  /// 是否正在显示完成结果或收起刷新、加载、二楼操作。
  bool get isFinishing => this == refreshFinish || this == loadFinish || this == twoLevelFinish;

  /// 返回普通刷新状态对应的加载状态。
  ///
  /// 例如 [refreshing] 映射为 [loading]。空闲、二楼或原本属于加载端的状态保持不变。
  RefreshState toFooter() => isHeader && !isTwoLevel ? values[index + 1] : this;

  /// 返回加载状态对应的普通刷新状态。
  ///
  /// 例如 [releaseToLoad] 映射为 [releaseToRefresh]。非加载状态保持不变。
  RefreshState toHeader() => isFooter ? values[index - 1] : this;
}

/// 指示器相对滚动内容的定位与尺寸策略。
///
/// 通过 [RefreshComponent.spinnerStyle] 设置。平移、拉伸或覆盖以当前滚动轴为准，
/// 内容是否跟随移动还取决于 [RefreshComponent.translateContent] 和容器的平移开关。
enum SpinnerStyle {
  /// 保持基准尺寸并随拖动从边缘平移进入，适合 [ClassicsHeader]。
  translate,

  /// 按实际拉出距离调整主轴尺寸，适合 [WaterDropHeader] 等需要跟随拉伸的样式。
  scale,

  /// 固定在内容后面，平移内容后逐渐露出。
  ///
  /// 默认仅显示露出的部分，可分别用 [SmartRefreshLayout.enableClipHeaderWhenFixedBehind]
  /// 或 [SmartRefreshLayout.enableClipFooterWhenFixedBehind] 关闭裁剪。
  fixedBehind,

  /// 保持基准尺寸并固定在前景。
  ///
  /// 若希望指示器覆盖原地不动的列表，可同时将 [RefreshComponent.translateContent] 设为 `false`。
  fixedFront,

  /// 使用整个容器的主轴尺寸，由指示器自行确定绘制位置。
  ///
  /// 适合 [MaterialHeader] 或 [TwoLevelHeader]。自定义绘制可从 [RefreshMetrics.offset] 获取实际展开距离。
  matchLayout,
}

/// 一次状态通知或构建时某一端的不可变数据。
///
/// [SmartRefreshLayout.onMoving]、[RefreshComponent.build] 等接口会提供快照。
/// 尺寸以逻辑像素计量，进度允许超过 `1`。需要最新值时可读取 [RefreshController.metrics]。
@immutable
class RefreshMetrics {
  /// 创建包含状态、方向、位移、触发距离和执行结果的快照。
  ///
  /// 通常使用容器传入的实例。独立预览或测试指示器时可手动构造，
  /// 其中 [offset] 应为非负值，[trigger] 和 [height] 应大于零。
  const RefreshMetrics({
    required this.state,
    required this.isHeader,
    required this.isDragging,
    required this.offset,
    required this.height,
    required this.trigger,
    required this.maxDragHeight,
    required this.horizontalPercent,
    required this.success,
    required this.noMoreData,
    required this.lastUpdated,
  });

  /// 整个容器的主状态。
  ///
  /// 头尾组件均可接收状态变化，使用 [isActive] 判断是否属于当前一端。
  final RefreshState state;

  /// 快照是否来自刷新端，`false` 表示加载端。
  ///
  /// 与列表是否反向或水平滚动无关。
  final bool isHeader;

  /// 容器是否正在处理边缘拖动。
  ///
  /// 运行中再次拖动也可为 `true`，程序展开和回弹通常为 `false`。
  final bool isDragging;

  /// 这一端已展开的非负距离，单位为逻辑像素。
  ///
  /// 另一端展开时此值为零。需要区分正负方向时读取 [RefreshController.offset]。
  final double offset;

  /// 当前一端的基准高度，即容器配置的头部或尾部尺寸。
  ///
  /// 横向模式下沿水平轴计量。它可能与 [trigger] 或实际绘制尺寸不同。
  final double height;

  /// 应用倍率或绝对距离规则后得到的基础触发距离。
  ///
  /// [TwoLevelHeader] 在此基础上计算自己的刷新与二楼阈值。
  final double trigger;

  /// 根据本端最大拖动参数换算出的距离上限。
  ///
  /// 该值约束常规拉动，二楼打开时则按整个视口展开。
  final double maxDragHeight;

  /// 最近一次指针位置沿交叉轴的归一化比例，范围为 `0` 到 `1`。
  ///
  /// 竖向滚动时从左到右计量，横向滚动时从上到下计量，初始值为 `0.5`。
  final double horizontalPercent;

  /// 最近一次提交的刷新或加载结果是否成功，初始为 `true`。
  ///
  /// 建议仅在正常任务的完成阶段使用。取消或强制收起不会产生新的业务结果。
  final bool success;

  /// 生成快照时是否已标记末页，来源为 [RefreshController.noMoreData]。
  final bool noMoreData;

  /// 容器最近一次成功刷新的本地时间。
  ///
  /// 首次成功前取当前控制器绑定时的初始化时间，加载更多和刷新失败不会更新此值。
  final DateTime lastUpdated;

  /// 当前展开距离与基础触发距离之比，即 `offset / trigger`。
  ///
  /// 等于 `1` 表示达到基础阈值。绘制有界进度条时可用 `percent.clamp(0.0, 1.0)`，
  /// 判断松手是否触发请使用 [isArmed]。
  double get percent => offset / trigger;

  /// 主状态是否属于当前快照对应的方向。
  ///
  /// 空闲时即使末页提示仍可见，也会返回 `false`。
  bool get isActive => isHeader ? state.isHeader : state.isFooter;

  /// 当前一端是否处于刷新或加载运行状态，包含仅动画模式。
  bool get isRunning =>
      isActive && (state == RefreshState.refreshing || state == RefreshState.loading);

  /// 当前一端是否进入刷新、加载或二楼的结束阶段。
  bool get isFinishing => isActive && state.isFinishing;

  /// 当前一端是否已进入松手触发状态，包含进入二楼的情况。
  bool get isArmed => isActive && state.isReleaseToOpening;
}
