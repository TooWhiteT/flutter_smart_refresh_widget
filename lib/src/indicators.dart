part of '../flutter_smart_refresh_widget.dart';

/// 只在展示动画时持有 ticker，重绘限制在指示器内。
class _AnimatedPaint extends StatefulWidget {
  const _AnimatedPaint({
    required this.duration,
    required this.paint,
    this.repeat = true,
    this.active = true,
  });
  final Duration duration;
  final void Function(Canvas canvas, Size size, double progress) paint;
  final bool repeat;
  final bool active;

  @override
  State<_AnimatedPaint> createState() => _AnimatedPaintState();
}

class _AnimatedPaintState extends State<_AnimatedPaint> with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(vsync: this);

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _clock.duration = widget.duration;
    _clock.reset();
    if (!widget.active) return;
    if (widget.repeat) {
      _clock.repeat();
    } else {
      _clock.forward();
    }
  }

  @override
  void didUpdateWidget(_AnimatedPaint oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active ||
        oldWidget.repeat != widget.repeat ||
        oldWidget.duration != widget.duration) {
      _start();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.infinite,
      painter: _Frame((canvas, size) => widget.paint(canvas, size, _clock.value), repaint: _clock),
    ),
  );
}

class _Frame extends CustomPainter {
  _Frame(this.draw, {required Listenable repaint}) : super(repaint: repaint);
  final void Function(Canvas canvas, Size size) draw;
  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);
  @override
  bool shouldRepaint(_Frame oldDelegate) => draw != oldDelegate.draw;

  @override
  bool shouldRebuildSemantics(_Frame oldDelegate) => false;
}

/// 以三个依次缩放的圆点显示分页加载状态。
///
/// 传给 [SmartRefreshLayout.footer]，运行时每轮 750 毫秒，相邻圆点错开 120 毫秒。
/// 无额外完成提示停留时间。需要显示具体结果文字时可选用 [ClassicsFooter]。
class BallPulseFooter extends _PaintedComponent {
  /// 创建脉冲指示器，默认按 [SpinnerStyle.translate] 移入。
  ///
  /// 圆点半径依据可用区域的短边和 [spacing] 自动计算。请为三个圆点保留足够的绘制空间。
  const BallPulseFooter({
    super.spinnerStyle,
    this.normalColor = const Color(0xffeeeeee),
    this.animatingColor = const Color(0xffe75946),
    this.spacing = 4,
  });

  /// 未运行时三个静止圆点的颜色，默认浅灰色。
  final Color normalColor;

  /// 加载或刷新运行期间的圆点颜色，默认橙红色。
  final Color animatingColor;

  /// 相邻圆点原始外缘之间的距离，默认 `4` 逻辑像素。
  ///
  /// 若间距的两倍达到或超过可用短边，圆点半径将为零。
  final double spacing;

  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) => _AnimatedPaint(
    active: metrics.isRunning,
    duration: const Duration(milliseconds: 750),
    paint: (canvas, size, t) {
      final radius = math.max(0.0, (size.shortestSide - spacing * 2) / 6);
      final paint = Paint()..color = metrics.isRunning ? animatingColor : normalColor;
      for (int i = 0; i < 3; i++) {
        final fraction = (t - .16 * (i + 1)) % 1;
        final scale = metrics.isRunning ? .3 + .7 * math.cos(math.pi * fraction).abs() : 1;
        final center = size.center(Offset.zero) + Offset((i - 1) * (2 * radius + spacing), 0);
        canvas.drawCircle(center, radius * scale, paint);
      }
    },
  );
}

void _wave(Canvas canvas, double width, double top, double dy, double x, Color color) {
  canvas.drawPath(
    Path()
      ..lineTo(0, top)
      ..quadraticBezierTo(width * x, top + dy, width, top)
      ..lineTo(width, 0)
      ..close(),
    Paint()..color = color,
  );
}

/// 从下拉波浪和圆点过渡到雷达扫描动画的后置指示器。
///
/// 采用 [SpinnerStyle.fixedBehind]。松手后波浪衰减，运行期间绘制雷达，
/// 正常结束时播放 400 毫秒的扩散动画。可通过 [enableHorizontalDrag] 让波峰跟随手指。
class BezierRadarHeader extends _PaintedComponent {
  /// 创建使用 [primaryColor] 作为波浪背景、[accentColor] 绘制前景的雷达刷新头。
  const BezierRadarHeader({
    this.primaryColor = const Color(0xff222222),
    this.accentColor = const Color(0xffffffff),
    this.enableHorizontalDrag = false,
  }) : super(
         spinnerStyle: SpinnerStyle.fixedBehind,
         finishDuration: const Duration(milliseconds: 400),
       );

  /// 波浪与雷达底色，默认接近黑色。
  final Color primaryColor;

  /// 圆点、扫描圆环及结束扩散效果的前景色，默认为白色。
  final Color accentColor;

  /// 是否根据 [RefreshMetrics.horizontalPercent] 调整波浪控制点，默认为 `false`。
  ///
  /// 关闭时波浪控制点保持居中。此选项不改变列表的主滚动方向。
  final bool enableHorizontalDrag;

  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) =>
      _Radar(header: this, metrics: metrics);
}

class _Radar extends StatefulWidget {
  const _Radar({required this.header, required this.metrics});
  final BezierRadarHeader header;
  final RefreshMetrics metrics;
  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> {
  double _crest = 0;

  bool get _released =>
      widget.metrics.isRunning ||
      widget.metrics.state == RefreshState.refreshReleased ||
      widget.metrics.state == RefreshState.loadReleased;

  void _updateCrest() {
    final m = widget.metrics;
    if (!_released && !m.isFinishing) _crest = math.max(0.0, m.offset - m.height) * 1.9;
  }

  @override
  void initState() {
    super.initState();
    _updateCrest();
  }

  @override
  void didUpdateWidget(_Radar oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateCrest();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.metrics;
    final h = widget.header;
    final released = _released;
    final finishing = m.isFinishing;
    return _AnimatedPaint(
      active: released || finishing,
      repeat: !finishing,
      duration: Duration(milliseconds: finishing ? 400 : 72000),
      paint: (canvas, size, t) {
        final ms = t * 72000;
        final center = Offset(size.width / 2, math.min(m.height, m.offset) / 2);
        final paint = Paint()..color = h.accentColor;
        if (!m.isHeader) {
          canvas.translate(0, size.height);
          canvas.scale(1, -1);
        }
        double wave = _crest;
        if (released) {
          final p = Curves.decelerate.transform((ms / 800).clamp(0, 1)) * 5;
          const heights = [1.0, 0.0, -.8, 0.0, -.4, 0.0];
          final i = p.floor().clamp(0, 4);
          wave *= heights[i] + (heights[i + 1] - heights[i]) * (p - i);
        }
        _wave(
          canvas,
          size.width,
          math.min(m.height, m.offset),
          finishing ? 0 : wave,
          h.enableHorizontalDrag ? m.horizontalPercent : .5,
          h.primaryColor,
        );
        if (finishing) {
          canvas.drawCircle(center, Curves.decelerate.transform(t) * size.longestSide, paint);
          return;
        }
        if (!released || ms < 300) {
          final p = m.percent;
          final over = p > 1 ? (p - 1) / p : 0.0;
          final spacing = (p - over) * size.width / 7;
          final radius = 7 * (1 - 1 / (m.offset / 10 + 1));
          final opacity =
              (1 - math.pow(m.offset / 800 + 1, -15)) * (released ? math.pow(1 - ms / 300, 2) : 1);
          for (int i = -3; i <= 3; i++) {
            paint.color = h.accentColor.withValues(alpha: opacity * (1 - 2 * i.abs() / 7));
            canvas.drawCircle(
              Offset(center.dx + i * spacing, m.offset * (1 - over / 2) / 2),
              radius,
              paint,
            );
          }
        } else {
          final scale = Curves.easeInOut.transform(((ms - 300) / 300).clamp(0, 1));
          final phase = math.max(0, ms - 600) % 720 / 720;
          final sweep = math.pi * (1 - math.cos(math.pi * phase));
          for (final r in [20.0, 27.0]) {
            final disk = r == 20;
            paint
              ..style = disk ? PaintingStyle.fill : PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = h.accentColor;
            canvas.drawCircle(center, r * scale, paint);
            paint.color = h.primaryColor.withValues(alpha: 1 / 3);
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r * scale),
              -math.pi / 2,
              sweep,
              disk,
              paint,
            );
          }
        }
      },
    );
  }
}

/// 根据下拉距离显示箭头并在刷新时绘制旋转圆弧的指示器。
///
/// 默认使用 [SpinnerStyle.matchLayout] 覆盖在内容前方。开启 [showBezierWave]
/// 后会绘制波浪并默认带动列表平移。可用 [SmartRefreshLayout.enableHeaderTranslationContent]
/// 单独覆盖平移行为。
class MaterialHeader extends _PaintedComponent {
  /// 创建可配置波浪、底盘和圆弧配色的刷新头。
  ///
  /// [diameter] 必须大于零。只需一个圆弧颜色时，可给 [colors] 传入单元素列表。
  const MaterialHeader({
    this.showBezierWave = false,
    this.primaryColor = const Color(0xff11bbff),
    this.circleColor = const Color(0xfffafafa),
    this.colors = const [
      Color(0xff0099cc),
      Color(0xffff4444),
      Color(0xff669900),
      Color(0xffaa66cc),
      Color(0xffff8800),
    ],
    this.diameter = 40,
  }) : assert(diameter > 0),
       super(spinnerStyle: SpinnerStyle.matchLayout, translateContent: showBezierWave);

  /// 是否在圆盘后绘制跟随下拉位移的波浪，默认为 `false`。
  final bool showBezierWave;

  /// 开启 [showBezierWave] 后的波浪填充颜色，默认为亮蓝色。
  final Color primaryColor;

  /// 圆形底盘的填充颜色，默认接近白色。
  final Color circleColor;

  /// 刷新时圆弧依次使用的颜色列表。
  ///
  /// 默认含五种颜色。传入空列表时使用备用蓝色，建议显式提供至少一种颜色以保持圆弧旋转。
  final List<Color> colors;

  /// 圆形底盘的直径，默认 `40` 逻辑像素。
  ///
  /// 箭头和圆弧随直径同比例缩放。停留距离仍由容器的头部或尾部尺寸决定。
  final double diameter;

  static final _circle = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: 20));
  static final _arrow = Path()
    ..moveTo(-5, 0)
    ..lineTo(5, 0)
    ..lineTo(0, 5)
    ..close();

  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) => _AnimatedPaint(
    active: metrics.isRunning || metrics.isFinishing,
    duration: Duration(milliseconds: metrics.isFinishing ? 300 : 1332 * math.max(1, colors.length)),
    repeat: !metrics.isFinishing,
    paint: (canvas, size, t) {
      final m = metrics;
      if (!m.isHeader) {
        canvas.translate(0, size.height);
        canvas.scale(1, -1);
      }
      if (showBezierWave) {
        _wave(
          canvas,
          size.width,
          math.min(m.offset, m.height),
          1.9 * math.max(0, m.offset - m.height),
          .5,
          primaryColor,
        );
      }
      canvas.translate(size.width / 2, math.min(m.offset - diameter / 2, m.offset / 2));
      canvas.scale((m.isFinishing ? 1 - t : 1.0) * diameter / 40);
      canvas.drawShadow(_circle, const Color(0x66000000), 4, false);
      canvas.drawPath(_circle, Paint()..color = circleColor);
      final progress = t * colors.length;
      final phase = progress % 1;
      final paint = Paint()
        ..color = colors.isEmpty
            ? const Color(0xff0099cc)
            : colors[progress.floor() % colors.length]
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.square;
      final drag = m.offset / m.height;
      final trimmed = ((drag - .4) * 5 / 3).clamp(0.0, 1.0);
      final tension = (drag - 1).clamp(0.0, 2.0) / 4;
      final sweep = m.isRunning ? .08 + .72 * math.pow(math.sin(phase * math.pi), 2) : trimmed * .8;
      final rotation = m.isRunning
          ? progress * 2 - sweep / 2
          : (-.25 + .4 * trimmed + 4 * tension * (1 - tension)) / 2;
      canvas.rotate(rotation * math.pi * 2);
      canvas.drawArc(const Rect.fromLTWH(-9, -9, 18, 18), 0, sweep * math.pi * 2, false, paint);
      if (!m.isRunning && trimmed > 0) {
        canvas.rotate(sweep * math.pi * 2);
        canvas.translate(9, 0);
        canvas.scale(trimmed);
        canvas.drawPath(_arrow, paint..style = PaintingStyle.fill);
      }
    },
  );
}
