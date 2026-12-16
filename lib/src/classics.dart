part of '../flutter_smart_refresh_widget.dart';

/// 经典指示器的可见文案和绘制型指示器的读屏文案。
///
/// [RefreshStrings.new] 默认使用简体中文，支持按字段替换。[RefreshStrings.english]
/// 提供整套英文。应用切换语言时可分别更新 [ClassicsHeader.strings] 和
/// [SmartRefreshDefaults.semanticsStrings]。
@immutable
class RefreshStrings {
  /// 使用简体中文默认值创建文案，可仅覆盖需要更改的提示。
  ///
  /// 例如 `const RefreshStrings(refreshing: '同步中', refreshFinish: '已同步')`。
  const RefreshStrings({
    this.pullDown = '下拉可以刷新',
    this.pullUp = '上拉加载更多',
    this.releaseRefresh = '释放立即刷新',
    this.releaseLoad = '释放立即加载',
    this.refreshing = '正在刷新…',
    this.loading = '正在加载…',
    this.refreshFinish = '刷新完成',
    this.loadFinish = '加载完成',
    this.refreshFailed = '刷新失败',
    this.loadFailed = '加载失败',
    this.lastUpdate = '上次更新',
    this.noMore = '没有更多数据了',
    this.twoLevel = '释放进入二楼',
  });

  /// 创建英文刷新、加载、更新时间和二楼提示。
  ///
  /// 将返回的对象传给 [ClassicsHeader.strings]、[ClassicsFooter.strings] 或
  /// [SmartRefreshDefaults.semanticsStrings]。
  const RefreshStrings.english()
    : this(
        pullDown: 'Pull Down To Refresh',
        pullUp: 'Pull Up To Load More',
        releaseRefresh: 'Release To Refresh',
        releaseLoad: 'Release To Load More',
        refreshing: 'Refreshing…',
        loading: 'Loading…',
        refreshFinish: 'Refresh Success',
        loadFinish: 'Load Success',
        refreshFailed: 'Refresh Failed',
        loadFailed: 'Load Failed',
        lastUpdate: 'Last Update',
        noMore: 'No More Data',
        twoLevel: 'Release To Second Floor',
      );

  /// 头部尚未达到刷新条件时的下拉提示。
  final String pullDown;

  /// 尾部尚未达到加载条件时的上拉提示。
  final String pullUp;

  /// 进入 [RefreshState.releaseToRefresh] 时提示松手刷新的文字。
  final String releaseRefresh;

  /// 进入 [RefreshState.releaseToLoad] 时提示松手加载的文字。
  final String releaseLoad;

  /// 确认刷新后回到停留位置及刷新运行期间的文字。
  final String refreshing;

  /// 确认加载后回到停留位置及加载运行期间的文字。
  final String loading;

  /// 刷新成功时的完成提示。
  final String refreshFinish;

  /// 加载成功且未标记末页时的完成提示。
  final String loadFinish;

  /// 刷新回调失败或手动报告失败时的提示。
  final String refreshFailed;

  /// 加载回调失败或手动报告失败时的提示。
  final String loadFailed;

  /// 默认时间格式中显示在日期之前的文字。
  ///
  /// 设置 [ClassicsHeader.timeFormatter] 后，整行文本由格式化函数生成。
  final String lastUpdate;

  /// 加载端已标记末页时优先显示的文字。
  ///
  /// 在 [RefreshController.noMoreData] 为 `true` 时覆盖常规加载状态文案。
  final String noMore;

  /// 继续下拉至二楼阈值后提示松手进入的文字。
  final String twoLevel;

  String _label(RefreshMetrics m) {
    if (!m.isHeader && m.noMoreData) return noMore;
    return switch (m.state) {
      RefreshState.releaseToRefresh => releaseRefresh,
      RefreshState.releaseToLoad => releaseLoad,
      RefreshState.releaseToTwoLevel => twoLevel,
      RefreshState.refreshing || RefreshState.refreshReleased => refreshing,
      RefreshState.loading || RefreshState.loadReleased => loading,
      RefreshState.refreshFinish => m.success ? refreshFinish : refreshFailed,
      RefreshState.loadFinish => m.success ? loadFinish : loadFailed,
      _ => m.isHeader ? pullDown : pullUp,
    };
  }
}

/// 通过箭头、旋转图标、状态文字和上次更新时间展示刷新进度。
///
/// 默认用于 [SmartRefreshLayout.header]。通过 [strings] 替换提示文字，
/// 使用 [timeFormatter] 自定义时间行，或设置 `enableLastTime: false` 隐藏它。
/// 需要相同风格的分页尾部时可选用 [ClassicsFooter]。
class ClassicsHeader extends RefreshComponent {
  /// 创建经典指示器，默认随内容平移并在完成后保留提示 500 毫秒。
  ///
  /// 布局由 [spinnerStyle] 指定，完成提示时长由 [finishDuration] 控制。
  /// 建议根据 [SmartRefreshLayout.headerHeight] 同时调整图标尺寸和字号。
  const ClassicsHeader({
    super.spinnerStyle,
    super.finishDuration = const Duration(milliseconds: 500),
    this.primaryColor = const Color(0x00000000),
    this.accentColor = const Color(0xff666666),
    this.timeColor,
    this.enableLastTime = true,
    this.timeFormatter,
    this.textSizeTitle = 15,
    this.textSizeTime = 12,
    this.drawableSize = 20,
    this.drawableMarginRight = 20,
    this.strings = const RefreshStrings(),
  });

  /// 指示器背景色，默认为透明色。
  final Color primaryColor;

  /// 状态标题、箭头和旋转图标的颜色，默认深灰色。
  final Color accentColor;

  /// 上次更新时间的文字颜色。
  ///
  /// 未指定时，默认主题使用灰色，自定义主题使用 [accentColor] 的 80% 不透明度。
  final Color? timeColor;

  /// 是否在刷新头标题下方显示上次更新时间，默认为 `true`。
  ///
  /// 作为加载尾使用时始终隐藏时间行。
  final bool enableLastTime;

  /// 将 [RefreshMetrics.lastUpdated] 格式化为完整时间行的函数。
  ///
  /// 默认显示 [RefreshStrings.lastUpdate] 加月、日、小时和分钟。提供自定义函数时请返回
  /// 包含前缀的完整文字，例如 `timeFormatter: (t) => '更新于 ${t.hour} 时'`。
  /// 此函数在构建时执行，适合使用已读取的数据，不会按分钟自动刷新。
  final String Function(DateTime time)? timeFormatter;

  /// 主状态标题的字号，默认 `15`。空间不足时图标与文字整体缩小以适应可用空间。
  final double textSizeTitle;

  /// 时间行的字号，默认 `12`，仅在显示时间行时生效。
  final double textSizeTime;

  /// 箭头和旋转图标所在方形区域的边长，默认 `20` 逻辑像素。
  final double drawableSize;

  /// 图标与文字之间的间距，默认 `20` 逻辑像素。
  ///
  /// 标题另一侧保留对称空间，使文字在整个指示器中居中。
  final double drawableMarginRight;

  /// 当前经典指示器的文案，默认简体中文。
  ///
  /// 该配置独立于 [SmartRefreshDefaults.semanticsStrings]，可传入 [RefreshStrings.english]。
  final RefreshStrings strings;

  String _time(DateTime t) {
    if (timeFormatter != null) return timeFormatter!(t);
    String pad(int n) => n.toString().padLeft(2, '0');
    return '${strings.lastUpdate} ${t.month}-${t.day} ${pad(t.hour)}:${pad(t.minute)}';
  }

  @override
  Widget build(BuildContext context, RefreshMetrics metrics) => _ClassicView(this, metrics);

  Widget _content(RefreshMetrics metrics) {
    final title = strings._label(metrics);
    final showTime = enableLastTime && metrics.isHeader;
    final running =
        metrics.isRunning ||
        metrics.state == RefreshState.refreshReleased ||
        metrics.state == RefreshState.loadReleased;
    final hidden = metrics.isFinishing || !metrics.isHeader && metrics.noMoreData;
    final flip = metrics.isHeader
        ? metrics.state == RefreshState.releaseToRefresh
        : metrics.state != RefreshState.releaseToLoad;
    final secondary =
        timeColor ??
        (accentColor == const Color(0xff666666)
            ? const Color(0xff7c7c7c)
            : accentColor.withValues(alpha: .8));
    return ColoredBox(
      color: primaryColor,
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                dimension: drawableSize,
                child: hidden
                    ? null
                    : running
                    ? _AnimatedPaint(
                        duration: const Duration(milliseconds: 1000),
                        paint: (canvas, size, t) =>
                            _ClassicPainter.draw(canvas, size, accentColor, t),
                      )
                    : AnimatedRotation(
                        turns: flip ? .5 : 0,
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        child: CustomPaint(painter: _ClassicPainter(accentColor)),
                      ),
              ),
              SizedBox(width: drawableMarginRight),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      style: TextStyle(color: accentColor, fontSize: textSizeTitle, height: 1.35),
                    ),
                  ),
                  if (showTime)
                    Text(
                      _time(metrics.lastUpdated),
                      maxLines: 1,
                      style: TextStyle(color: secondary, fontSize: textSizeTime, height: 1.35),
                    ),
                ],
              ),
              SizedBox(width: drawableSize + drawableMarginRight),
            ],
          ),
        ),
      ),
    );
  }
}

/// 经典样式只随状态、数据和配置变化。拖动位移由外层处理。
class _ClassicView extends StatefulWidget {
  const _ClassicView(this.component, this.metrics);

  final ClassicsHeader component;
  final RefreshMetrics metrics;

  @override
  State<_ClassicView> createState() => _ClassicViewState();
}

class _ClassicViewState extends State<_ClassicView> {
  late Widget _content = widget.component._content(widget.metrics);

  @override
  void didUpdateWidget(_ClassicView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = oldWidget.metrics;
    final next = widget.metrics;
    if (oldWidget.component != widget.component ||
        old.state != next.state ||
        old.isHeader != next.isHeader ||
        old.lastUpdated != next.lastUpdated ||
        old.success != next.success ||
        old.noMoreData != next.noMoreData) {
      _content = widget.component._content(next);
    }
  }

  @override
  Widget build(BuildContext context) => _content;
}

/// 供 [SmartRefreshLayout.footer] 使用的经典分页指示器。
///
/// 沿用 [ClassicsHeader] 的颜色、尺寸和文案设置，隐藏更新时间。
/// 标记末页后隐藏箭头并显示 [RefreshStrings.noMore]。
class ClassicsFooter extends ClassicsHeader {
  /// 创建与经典头部风格一致的加载尾。
  ///
  /// 用 [strings] 修改加载提示，用 [finishDuration] 控制完成提示的停留时间。
  /// 要在结束后保留末页文字，可启用 [SmartRefreshLayout.enableFooterFollowWhenNoMoreData]。
  const ClassicsFooter({
    super.spinnerStyle,
    super.finishDuration,
    super.primaryColor,
    super.accentColor,
    super.textSizeTitle,
    super.drawableSize,
    super.drawableMarginRight,
    super.strings,
  }) : super(enableLastTime: false);
}

class _ClassicPainter extends CustomPainter {
  const _ClassicPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size, color, null);

  static void draw(Canvas canvas, Size size, Color color, double? progress) {
    final w = size.shortestSide;
    final paint = Paint()
      ..color = color
      ..strokeWidth = w * 2 / 15;
    canvas.translate(size.width / 2, size.height / 2);
    if (progress == null) {
      final half = (w - paint.strokeWidth * math.sqrt2) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(0, -w / 2)
          ..lineTo(0, half)
          ..moveTo(-half, 0)
          ..lineTo(0, half)
          ..lineTo(half, 0),
        paint..style = PaintingStyle.stroke,
      );
    } else {
      paint.strokeCap = StrokeCap.round;
      canvas.rotate((progress * 12).floor() * math.pi / 6);
      for (int i = 0; i < 12; i++) {
        paint.color = color.withValues(alpha: color.a * (i + 1) / 12);
        canvas.drawLine(Offset(0, w * .23), Offset(0, w * .43), paint);
        canvas.rotate(math.pi / 6);
      }
    }
  }

  @override
  bool shouldRepaint(_ClassicPainter old) => color != old.color;
}
