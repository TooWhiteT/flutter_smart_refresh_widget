part of '../flutter_smart_refresh_widget.dart';

/// 支持拖动挡板接球的交互式刷新头。
///
/// 将该组件传给 [SmartRefreshLayout.header]。在运行阶段沿指示器内的竖向拖动挡板，
/// 击中方块时增加分数。刷新任务的结束仍由业务回调或 [RefreshController] 决定。
class FunGameHitBlockHeader extends _PaintedComponent {
  /// 创建可在刷新期间接收手势的挡板指示器。
  ///
  /// 绘制区域会根据可用宽高缩放，可通过 [SmartRefreshLayout.headerHeight] 调整空间。
  const FunGameHitBlockHeader({
    this.primaryColor = const Color(0xff132e33),
    this.accentColor = const Color(0xff88edd0),
  }) : super(interactive: true);

  /// 交互区域的背景色，默认为深青色。
  final Color primaryColor;

  /// 挡板、方块及分数文字的基准颜色，默认为浅青色。
  final Color accentColor;
  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) =>
      _Arcade(running: metrics.isRunning, blocks: true, base: primaryColor, accent: accentColor);
}

/// 在刷新期间通过拖动接收环收集光点的交互式指示器。
///
/// 运行时可在指示器内上下拖动接收环。得分只影响指示器的显示，业务刷新独立完成。
class FunGameCatchHeader extends _PaintedComponent {
  /// 创建支持拖动接收环的刷新头，默认随内容平移。
  ///
  /// 可用 [SmartRefreshLayout.headerHeight] 调整交互区域的高度。
  const FunGameCatchHeader({
    this.primaryColor = const Color(0xff282450),
    this.accentColor = const Color(0xffffd580),
  }) : super(interactive: true);

  /// 接收区域的背景色，默认为深紫色。
  final Color primaryColor;

  /// 接收环、光晕和分数的基准颜色，默认为浅黄色。
  final Color accentColor;
  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) =>
      _Arcade(running: metrics.isRunning, blocks: false, base: primaryColor, accent: accentColor);
}

class _Arcade extends StatefulWidget {
  const _Arcade({
    required this.blocks,
    required this.running,
    required this.base,
    required this.accent,
  });
  final bool blocks;
  final bool running;
  final Color base;
  final Color accent;
  @override
  State<_Arcade> createState() => _ArcadeState();
}

class _ArcadeState extends State<_Arcade> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _last = 0;
  double _pad = 65;
  Offset _ball = const Offset(164, 67);
  Offset _velocity = const Offset(-132, 83);
  final _removed = <int>{};
  final _score = ValueNotifier(0);
  final _frames = ValueNotifier(Duration.zero);
  int _turn = 0;
  bool _manual = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    if (widget.running) _ticker.start();
  }

  @override
  void didUpdateWidget(_Arcade oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running) {
      if (widget.running) {
        _last = 0;
        _ticker.start();
      } else {
        _ticker.stop();
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _score.dispose();
    _frames.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    const dt = 1 / 120;
    final now = elapsed.inMicroseconds / 1e6;
    _last = math.max(_last, now - .1);
    if (_last + dt > now) return;
    while (_last + dt <= now) {
      _last += dt;
      _step(dt);
    }
    _frames.value = elapsed;
  }

  Rect _brick(int i) => Rect.fromLTWH(10.0 + (i % 4) * 13, 9.0 + (i ~/ 4) * 16, 10, 13);

  void _step(double dt) {
    final next = _ball + _velocity * dt;
    if (!_manual) _pad = (next.dy + math.sin(_last * 5) * 8).clamp(17, 113);
    double x = next.dx;
    double y = next.dy;
    double vx = _velocity.dx;
    double vy = _velocity.dy;
    if (y <= 5 || y >= 125) {
      vy = -vy;
      y = y.clamp(5, 125);
    }
    if (widget.blocks) {
      if (x < 5) {
        x = 5;
        vx = vx.abs();
      }
      if (x >= 288 && _ball.dx < 288 && (y - _pad).abs() < 21) {
        vx = -vx.abs();
        vy = (vy + (y - _pad) * 3).clamp(-132, 132);
      }
      for (int i = 0; i < 28; i++) {
        if (_removed.contains(i)) continue;
        final box = _brick(i).inflate(4);
        if (box.contains(Offset(x, y))) {
          if (_ball.dx < box.left || _ball.dx > box.right) {
            vx = -vx;
          } else {
            vy = -vy;
          }
          _removed.add(i);
          _score.value++;
          if (_removed.length == 28) _removed.clear();
          break;
        }
      }
      if (x > 306) {
        x = 200;
        vx = -132;
        vy = 83;
      }
    } else if (x < 26) {
      if ((y - _pad).abs() < 18) _score.value++;
      _turn++;
      x = 292;
      y = 65 + 48 * math.sin(_turn * 8);
      vx = -175 - (_turn % 4) * 20;
      vy = 64 * math.cos(_turn * 17);
    }
    _ball = Offset(x, y);
    _velocity = Offset(vx, vy);
  }

  void _move(double y, double height) {
    _manual = true;
    _pad = (y / height * 130).clamp(17, 113);
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: widget.base,
    child: LayoutBuilder(
      builder: (context, box) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragDown: (e) => _move(e.localPosition.dy, box.maxHeight),
        onVerticalDragUpdate: (e) => _move(e.localPosition.dy, box.maxHeight),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(
              child: CustomPaint(
                painter: _Frame((canvas, size) {
                  final scale = math.min(size.width / 308, size.height / 132);
                  canvas.translate((size.width - 300 * scale) / 2, (size.height - 130 * scale) / 2);
                  canvas.scale(scale);
                  final paint = Paint()..color = widget.accent;
                  if (widget.blocks) {
                    canvas.drawRRect(
                      RRect.fromRectAndRadius(
                        Rect.fromLTWH(292, _pad - 17, 5, 34),
                        const Radius.circular(2.5),
                      ),
                      paint,
                    );
                    for (int i = 0; i < 28; i++) {
                      paint.color = widget.accent.withValues(alpha: .45 + (i % 4) * .17);
                      if (!_removed.contains(i)) {
                        canvas.drawRRect(
                          RRect.fromRectAndRadius(_brick(i), const Radius.circular(2)),
                          paint,
                        );
                      }
                    }
                  } else {
                    for (int i = 0; i < 50; i++) {
                      final p = Offset((i * 39.47 - _last * 14) % 300, (i * i * 37.1) % 130);
                      canvas.drawCircle(p, 1, paint..color = const Color(0x55ffffff));
                    }
                    canvas.drawCircle(
                      Offset(24, _pad),
                      15,
                      Paint()
                        ..style = PaintingStyle.stroke
                        ..color = widget.accent
                        ..strokeWidth = 3,
                    );
                    canvas.drawCircle(
                      _ball,
                      11,
                      paint..color = widget.accent.withValues(alpha: .25),
                    );
                  }
                  canvas.drawCircle(_ball, 5, paint..color = const Color(0xffffffff));
                }, repaint: _frames),
              ),
            ),
            Align(
              alignment: const Alignment(0, -.88),
              child: ValueListenableBuilder<int>(
                valueListenable: _score,
                builder: (_, score, _) => Text(
                  '$score',
                  style: TextStyle(color: widget.accent, fontSize: 14, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
