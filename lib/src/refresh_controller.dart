part of '../flutter_smart_refresh_widget.dart';

/// 控制一个 [SmartRefreshLayout] 的刷新、分页、动画和二楼。
///
/// 在页面的 [State] 中创建一次，通过 [SmartRefreshLayout.controller] 绑定，
/// 并在 [State.dispose] 中调用 [dispose]。同一实例同时绑定两个容器会抛出 [StateError]。
/// 若只使用异步回调且无须主动控制界面，可以省略控制器。
///
/// 大多数命令返回 `bool`，表示容器是否接受了操作。业务是否成功由回调的结果
/// 或手动完成时传入的参数决定。可用 [addListener] 观察 [state]、[offset] 和
/// [noMoreData]，仅在状态切换时执行的逻辑可放在 [SmartRefreshLayout.onStateChanged]。
///
/// ## 首次显示后主动刷新
///
/// {@example /test/api_examples_test.dart#firstPage}
class RefreshController extends ChangeNotifier {
  /// 创建一个尚未挂载的控制器，初始允许继续分页。
  ///
  /// 首次调用 [autoRefresh] 前请等待控件挂载，例如在首帧回调中检查 [isAttached]。
  /// 页面重建时应复用同一实例，替换控制器会使旧控制器的待处理命令失效。
  RefreshController();

  _RefreshEngine? _engine;
  bool _noMore = false;

  /// 是否已绑定到一个仍挂载的刷新容器。
  ///
  /// 在容器首次挂载前、卸载后或更换控制器后为 `false`。
  /// 此时仍可预设 [noMoreData]，依赖布局的控制命令会返回 `false`。
  bool get isAttached => _engine != null;

  /// 当前主状态，未绑定时为 [RefreshState.none]。
  ///
  /// 延迟启动的命令可能已经占用容器，此时仍可处于空闲状态。
  /// 判断新操作是否被接受时应检查对应方法的返回值。
  RefreshState get state => _engine?.state ?? RefreshState.none;

  /// 是否处于 [RefreshState.refreshing]。
  ///
  /// 包含仅播放动画的刷新，不包含下拉、松手回弹或完成提示阶段。
  bool get isRefreshing => state == RefreshState.refreshing;

  /// 是否处于 [RefreshState.loading]。
  ///
  /// 自动触底可先进入此状态，再调用 [SmartRefreshLayout.onLoadMore]。
  /// 仅播放加载动画时也会返回 `true`。
  bool get isLoading => state == RefreshState.loading;

  /// 是否已标记为末页。
  ///
  /// 为 `true` 时，手势和 [autoLoadMore] 均不会启动下一次加载。
  /// 成功刷新默认会清除此标记，或可主动调用 [resetNoMoreData]。
  bool get noMoreData => _noMore;

  /// 指示器沿滚动轴的有符号位移，单位为逻辑像素。
  ///
  /// 正值指向刷新端，负值指向加载端，未绑定时为 `0`。
  /// [SmartRefreshLayout.reverse] 只改变呈现方向。单端绘制请使用 [RefreshMetrics.offset]。
  double get offset => _engine?.offset ?? 0;

  /// 当前可见一端的不可变快照，未绑定时为 `null`。
  ///
  /// 位移为零时根据 [state] 决定方向，空闲时取刷新端。
  /// 留存旧快照不会自动更新，需要在监听器中重新读取。
  RefreshMetrics? get metrics => _engine?.metrics(offset == 0 ? !state.isFooter : offset > 0);

  /// 请求展开刷新头并调用 [SmartRefreshLayout.onRefresh]。
  ///
  /// [delay] 为启动前的等待时间，默认立即开始。等待期间容器已被占用。
  /// [duration] 仅控制展开段，默认取 [SmartRefreshLayout.reboundDuration]，
  /// 松手后回到停留位置的时长仍由容器控制。
  ///
  /// [dragRate] 指定目标位移。小于 `10` 时乘以头部高度，例如 `1.5` 表示高度的 1.5 倍。
  /// 大于等于 `10` 时按逻辑像素计算。省略时采用触发距离和最大位移的平均值，
  /// 最终位移会限制在零到最大位移之间。
  ///
  /// [animationOnly] 为 `true` 时跳过业务回调，需主动调用 [finishRefresh] 或
  /// [closeHeaderOrFooter]。普通刷新在回到停留位置后调用业务回调。
  ///
  /// 返回 `true` 表示已接受请求。未挂载、刷新被禁用、正在拖动或已有任务时返回 `false`。
  /// 若在等待或展开期间调用 [finishRefresh]，会收起并取消尚未执行的回调。
  bool autoRefresh({
    Duration delay = Duration.zero,
    Duration? duration,
    double? dragRate,
    bool animationOnly = false,
  }) => _engine?.auto(true, delay, duration, dragRate, animationOnly) ?? false;

  /// 请求展开加载尾并调用 [SmartRefreshLayout.onLoadMore]。
  ///
  /// [delay] 控制启动前等待，[duration] 控制展开时长，省略时使用容器的回弹时长。
  /// [dragRate] 小于 `10` 时按尾部高度的倍率计算，否则为逻辑像素。
  /// 默认目标为尾部触发距离和最大位移的平均值，最大不超过尾部位移上限。
  ///
  /// [animationOnly] 为 `true` 时仅播放动画，需调用 [finishLoadMore] 或
  /// [closeHeaderOrFooter] 收起。此方法不要求列表先滚到底，
  /// 也不受 [SmartRefreshLayout.enableAutoLoadMore] 的手势设置限制。
  ///
  /// 返回 `true` 表示已接受请求。未挂载、加载未启用、已到末页、拖动中或已有任务时返回 `false`。
  bool autoLoadMore({
    Duration delay = Duration.zero,
    Duration? duration,
    double? dragRate,
    bool animationOnly = false,
  }) => _engine?.auto(false, delay, duration, dragRate, animationOnly) ?? false;

  /// 仅展开刷新头并保持刷新动画，返回是否已接受请求。
  ///
  /// 等价于 `autoRefresh(animationOnly: true)`，不会调用 [SmartRefreshLayout.onRefresh]。
  /// 可在外部任务结束时调用 [finishRefresh] 显示结果，或调用 [closeHeaderOrFooter] 直接收起。
  bool autoRefreshAnimationOnly() => autoRefresh(animationOnly: true);

  /// 仅展开加载尾并保持加载动画，返回是否已接受请求。
  ///
  /// 等价于 `autoLoadMore(animationOnly: true)`，仍需启用加载且未到末页。
  /// 不会调用 [SmartRefreshLayout.onLoadMore]，由 [finishLoadMore] 或 [closeHeaderOrFooter] 收起。
  bool autoLoadMoreAnimationOnly() => autoLoadMore(animationOnly: true);

  /// 提交本次刷新结果并安排收起头部。
  ///
  /// [success] 默认为 `true`，成功时更新 [RefreshMetrics.lastUpdated]。
  /// [noMoreData] 为 `null` 时，成功刷新清除末页标记，失败保留原标记。
  /// 显式传入 `true` 可表示第一页已包含所有数据。
  ///
  /// [delay] 为收到完成指令后的等待时间。成功结果还需满足
  /// [SmartRefreshLayout.minimumLoadingDuration]，两段等待可重叠。
  /// 随后由 [RefreshComponent.onFinish] 决定提示停留时间。
  ///
  /// 未挂载、当前任务方向不符或已收到完成指令时返回 `false`。
  /// 在程序触发的等待、展开或释放回弹阶段提前结束，会直接收起并跳过待执行回调。
  ///
  /// ## 接入以回调通知结果的接口
  ///
  /// {@example /test/api_examples_test.dart#manual}
  bool finishRefresh({bool success = true, Duration delay = Duration.zero, bool? noMoreData}) =>
      _engine?.finish(true, success, delay, noMoreData ?? (success ? false : null)) ?? false;

  /// 提交本次分页结果并安排收起尾部。
  ///
  /// [success] 默认为 `true`。请求失败时可传入 `false` 允许再次尝试。
  /// [noMoreData] 为 `null` 时保留当前末页标记，传入 `true` 时阻止下一次加载。
  /// 建议先更新列表数据，再提交完成指令，以便收起时同步滚动。
  ///
  /// [delay] 从本次调用开始计时。成功还需满足 [SmartRefreshLayout.minimumLoadingDuration]，
  /// 之后显示完成提示。程序展开过程中提前调用会取消尚未执行的回调。
  /// 返回 `false` 表示未挂载、没有匹配的加载任务或任务正在结束。
  bool finishLoadMore({bool success = true, Duration delay = Duration.zero, bool? noMoreData}) =>
      _engine?.finish(false, success, delay, noMoreData) ?? false;

  /// 以成功且已到末页结束刷新，返回是否接受完成指令。
  ///
  /// 等价于 `finishRefresh(noMoreData: true)`。适合第一页就是最后一页的情况，
  /// 包括服务端明确告知结果为空且没有下一页。
  bool finishRefreshWithNoMoreData() => finishRefresh(noMoreData: true);

  /// 以成功且已到末页结束加载，返回是否接受完成指令。
  ///
  /// 等价于 `finishLoadMore(noMoreData: true)`。可在异步回调返回前调用，
  /// 此后该回调的自动完成不会覆盖末页标记。请求失败时应使用 [finishLoadMore] 报告失败。
  ///
  /// {@example /test/api_examples_test.dart#pagination}
  bool finishLoadMoreWithNoMoreData() => finishLoadMore(noMoreData: true);

  /// 将末页标记设置为 [value]，有变化时通知监听器。
  ///
  /// 可在绑定前设置。设置为 `true` 会阻止后续加载，但不会结束正在执行的任务。
  /// 如需同时结束加载并标记末页，请调用 [finishLoadMoreWithNoMoreData]。
  void setNoMoreData(bool value) {
    if (_noMore == value) return;
    _noMore = value;
    _engine?.paginationChanged();
    notifyListeners();
  }

  /// 清除末页标记，允许再次加载。
  ///
  /// 等价于 `setNoMoreData(false)`。可在切换筛选条件或重置分页游标时调用。
  /// 该操作本身不会发起请求。
  void resetNoMoreData() => setNoMoreData(false);

  /// 中止容器中的待执行命令或当前展示，并按回弹动画收起。
  ///
  /// 会跳过通常的完成提示等待，保留已有末页标记。正在显示二楼时转为关闭二楼。
  /// 已启动的网络请求仍由调用方负责取消，旧任务返回的 [Future] 不会自动结束后续任务。
  /// 若业务使用手动回调，也应自行识别过期结果。
  ///
  /// 返回 `false` 表示未挂载或没有可收起的操作和位移。
  bool closeHeaderOrFooter() => _engine?.close() ?? false;

  /// 请求展开 [TwoLevelHeader.child]，返回是否已接受进入操作。
  ///
  /// 需配置 [TwoLevelHeader]，启用容器刷新和二楼，且布局已有有效尺寸。
  /// 未挂载、容器忙碌或 [TwoLevelHeader.onTwoLevel] 拒绝进入时返回 `false`。
  /// 不会调用普通刷新回调。可监听 [RefreshState.twoLevel] 判断展开动画已完成。
  bool openTwoLevel() => _engine?.openFloor() ?? false;

  /// 收起已打开或正在展开的二楼，返回是否已开始关闭。
  ///
  /// 使用 [TwoLevelHeader.floorDuration] 回到列表，结束时进入 [RefreshState.none]。
  /// 未挂载、未进入二楼或正在关闭时返回 `false`。
  bool finishTwoLevel() => _engine?.closeFloor() ?? false;

  void _attach(_RefreshEngine engine) {
    if (_engine != null) {
      throw StateError('一个 RefreshController 不能同时绑定多个 SmartRefreshLayout。');
    }
    _engine = engine;
  }

  void _changed() => notifyListeners();
}
