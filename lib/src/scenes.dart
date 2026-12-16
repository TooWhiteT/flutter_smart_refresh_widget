part of '../flutter_smart_refresh_widget.dart';

/// 原版额外提供的场景头部共享这套时钟。每帧只重绘场景，不重建列表。
abstract class _SceneHeader extends _PaintedComponent {
  const _SceneHeader(
    this.primaryColor, {
    this.period = 1000,
    super.spinnerStyle = SpinnerStyle.fixedBehind,
    super.translateContent,
    super.finishDuration,
  });

  /// 指示器先填充的场景底色，透明色可让后方的列表内容透出。
  final Color primaryColor;

  /// 运行阶段一轮动画的时长，单位为毫秒。
  ///
  /// 完成阶段使用 [finishDuration]，与运行周期分开计算。
  final int period;

  /// 在 [canvas] 的可见区域 [size] 内按当前快照 [m] 绘制一帧。
  ///
  /// [t] 为本轮动画的归一化进度，拖动阶段可使用 [RefreshMetrics.percent]。
  /// 运行时按 [period] 循环，若配置了结束动画，结束时按 [finishDuration] 播放一次。
  /// 该方法由指示器调度，正常接入只需把组件传给 [SmartRefreshLayout.header]。
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t);

  @override
  Widget _buildVisual(BuildContext context, RefreshMetrics metrics) {
    final finish = metrics.isFinishing && finishDuration > Duration.zero;
    return _AnimatedPaint(
      duration: finish ? finishDuration : Duration(milliseconds: period),
      active: metrics.isRunning || finish,
      repeat: !finish,
      paint: (canvas, size, t) {
        if (!metrics.isHeader) canvas.translate(0, size.height - metrics.offset);
        final zone = Size(size.width, metrics.offset);
        canvas.clipRect(Offset.zero & zone);
        if (zone.isEmpty) return;
        canvas.drawColor(primaryColor, BlendMode.srcOver);
        paint(canvas, zone, metrics, t);
      },
    );
  }
}

class _Illustration {
  _Illustration(this.layers);
  final List<(Color, Path)> layers;
  late final Rect bounds = layers
      .map((l) => l.$2.getBounds())
      .reduce((a, b) => a.expandToInclude(b));
  double get ratio => bounds.height / bounds.width;

  void draw(Canvas canvas, Offset center, double width, {double? height, double angle = 0}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    canvas.scale(width / bounds.width, (height ?? width * ratio) / bounds.height);
    canvas.translate(-bounds.center.dx, -bounds.center.dy);
    final paint = Paint();
    for (final (color, path) in layers) {
      canvas.drawPath(path, paint..color = color);
    }
    canvas.restore();
  }
}

const _tau = math.pi * 2;

/// 以太阳升起和城镇缩放呈现下拉进度的后置指示器。
///
/// 松手刷新后太阳在城镇上方旋转。可通过 [SmartRefreshLayout.headerHeight] 调整场景的基准高度。
class PhoenixHeader extends _SceneHeader {
  /// 创建内置天空、太阳和城镇图形的刷新头，无需提供图片资源。
  const PhoenixHeader() : super(const Color(0xff38adc1));

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final w = size.width;
    final h = size.height;
    final p = m.percent.clamp(0.0, 1.0);
    final extra = math.max(0.0, m.percent - 1);
    _phoenixSky.draw(canvas, size.center(Offset.zero), math.max(w, h / _phoenixSky.ratio));
    final sun = math.min(m.height * .4, 40.0);
    _phoenixSun.draw(
      canvas,
      Offset(.3 * w + sun, m.height * (.1 + .5 * (1 - p)) + sun / 2),
      sun * (1 - .5 * extra).clamp(.3, 1.0),
      angle: _tau * (m.isRunning ? -t : .3 * p),
    );
    final width = w * (1 + .3 * extra);
    final height = math.min(width * _phoenixTown.ratio, m.height * .83 * (1 + .3 * extra));
    _phoenixTown.draw(
      canvas,
      Offset(w / 2, math.max(m.height * .1 * p + height / 2, h - height / 2)),
      width,
      height: height,
    );
  }
}

/// 通过云层、风线和飞机展示刷新过程的后置指示器。
///
/// 下拉时飞机向中间飞入，刷新完成时用 200 毫秒飞出右侧。
class TaurusHeader extends _SceneHeader {
  /// 创建飞机场景，以 [primaryColor] 指定天空底色，默认亮蓝色。
  const TaurusHeader({Color primaryColor = const Color(0xff11bbff)})
    : super(primaryColor, finishDuration: const Duration(milliseconds: 200));

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final w = size.width;
    final h = size.height;
    final p = m.percent.clamp(0.0, 1.0);
    final phase = m.isRunning ? t : 0.0;
    final cloudWidth = math.min(w * .82, m.height * 3.1);
    for (final side in [-1, 1]) {
      _taurusCloud.draw(
        canvas,
        Offset(w / 2 + side * w * .49, h - cloudWidth * .11 + math.cos(phase * _tau) * 4),
        cloudWidth,
      );
    }
    _taurusCloud.draw(canvas, Offset(w / 2, h + 7 + math.sin(phase * _tau) * 3), cloudWidth);
    if (m.isRunning) {
      final stroke = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2
        ..color = const Color(0x44ffffff);
      for (int i = 0; i < 8; i++) {
        final start = Offset(w - ((phase * 2 + i * .37) % 1) * (w + 50), h * (.1 + i * .09));
        canvas.drawLine(start, start + Offset(20 + i * 4, 0), stroke);
      }
    }
    _taurusAirplane.draw(
      canvas,
      Offset(
        w * p / 2 + (m.isFinishing ? (w / 2 + 65) * t : 0),
        m.height * (1 - p * .5) + math.sin(_tau * phase) * 5,
      ),
      65,
      height: 20,
      angle: -.3 * (1 - p) + math.sin(_tau * phase) * .06,
    );
  }
}

/// 通过降落伞、包裹和移动的云层显示刷新过程。
///
/// 推荐将 [SmartRefreshLayout.headerHeight] 设为 `150`，为降落伞和包裹留出空间。
/// 运行阶段每轮 2100 毫秒。
class DeliveryHeader extends _SceneHeader {
  /// 创建降落伞送货场景，以 [primaryColor] 指定天空底色，默认浅蓝色。
  const DeliveryHeader({Color primaryColor = const Color(0xffb8f0fc)})
    : super(primaryColor, period: 2100);

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final w = size.width;
    final h = size.height;
    final box = math.min(50.0, m.height * .32);
    final center = Offset(w / 2, h - m.height / 2 + math.sin(t * _tau * 2) * m.height / 13);
    if (m.isRunning || m.isFinishing) {
      for (int i = 0; i < 3; i++) {
        _deliveryCloud.draw(
          canvas,
          Offset(((i * .36 + (i + 1) * t) % 1) * (w + 66) - 33, m.height * (i + 2) / 6),
          62,
        );
      }
      canvas.translate(center.dx, center.dy);
      canvas.rotate(.09 * math.sin(_tau * t));
      final parachute = math.min(200.0, m.height * 1.3);
      _deliveryUmbrella.draw(
        canvas,
        Offset(0, -parachute * _deliveryUmbrella.ratio / 2 + 4),
        parachute,
      );
      _deliveryBox.draw(canvas, Offset(0, box / 4), box);
    } else {
      _deliveryBox.draw(canvas, Offset(w / 2, h - box * .75), box);
    }
  }
}

/// 用文件依次落入纸箱的动画表示刷新进行中。
///
/// 运行阶段每轮 1800 毫秒，轮换三种文件图形。可单独调整纸箱和背景的配色。
class DropBoxHeader extends _SceneHeader {
  /// 创建纸箱场景，以 [primaryColor] 指定背景、[accentColor] 指定纸箱颜色。
  const DropBoxHeader({
    Color primaryColor = const Color(0xff283645),
    this.accentColor = const Color(0xff6ea9ff),
  }) : super(primaryColor, period: 1800);

  /// 箱盖和箱体的基准颜色，箱体绘制时会降低不透明度。
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final step = t * 3;
    final close = math.max(0.0, math.sin(math.pi * ((step % 1 - .5) * 2)));
    final s = m.height / 5;
    canvas.translate(size.width / 2, size.height - 1.8 * s);
    canvas.scale(s);
    final paint = Paint()..color = accentColor.withValues(alpha: .59);
    final body = Path()
      ..moveTo(-1.2, 0)
      ..lineTo(0, -.6)
      ..lineTo(1.2, 0)
      ..lineTo(1.2, 1)
      ..lineTo(0, 1.6)
      ..lineTo(-1.2, 1)
      ..close();
    canvas.drawPath(body, paint);
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.scale(side, 1);
      final dx = .86 * (1 - close);
      final dy = .55 + .55 * close;
      paint.color = accentColor;
      canvas.drawPath(
        Path()
          ..lineTo(0, -.6)
          ..lineTo(dx, -.6 - dy)
          ..lineTo(1.2 + dx, -dy)
          ..lineTo(1.2, 0)
          ..lineTo(0, .6)
          ..lineTo(dx, .6 - dy)
          ..lineTo(1.2 + dx, -dy)
          ..lineTo(1.2, 0)
          ..lineTo(0, -.6)
          ..close(),
        paint,
      );
      canvas.restore();
    }
    if (m.isRunning) {
      final file = [_dropboxDrawable1, _dropboxDrawable2, _dropboxDrawable3][step.floor() % 3];
      canvas.clipPath(
        Path()
          ..moveTo(-2, -6)
          ..lineTo(2, -6)
          ..lineTo(2, 0)
          ..lineTo(1.2, 0)
          ..lineTo(0, .6)
          ..lineTo(-1.2, 0)
          ..lineTo(-2, 0)
          ..close(),
      );
      final p = math.min(1.0, (step % 1) * 2);
      file.draw(canvas, Offset(0, -4 + 4.6 * p * p), 1);
    }
  }
}

/// 让线段随拖动汇成文字并在刷新期间依次点亮的指示器。
///
/// 适合显示简短的英文标识，例如 `const StoreHouseHeader(text: 'NEWS-24')`。
/// 每轮动画 1200 毫秒，结束时用 250 毫秒散开。
class StoreHouseHeader extends _SceneHeader {
  /// 创建线条文字刷新头，使用 [primaryColor] 填充底色并以 [accentColor] 绘制 [text]。
  const StoreHouseHeader({
    this.text = 'StoreHouse',
    this.accentColor = const Color(0xffffffff),
    Color primaryColor = const Color(0xff333333),
  }) : super(primaryColor, period: 1200, finishDuration: const Duration(milliseconds: 250));

  /// 由内置线段字形绘制的文字，默认 `StoreHouse`。
  ///
  /// 支持英文字母、数字、连字符和句点。小写会转为大写，未收录字符留空。
  /// 空字符串只显示底色。较长的文字会按可用宽度缩小。
  final String text;

  /// 文字笔画的基准颜色，默认为白色。动画会调整每段笔画的不透明度。
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    if (text.isEmpty) return;
    final scale = math.min(size.width * .85 / (text.length * 62), m.height * .005);
    final letters = text.toUpperCase();
    final paint = Paint()
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    canvas.translate(-(letters.length * 62 - 15) / 2, -36);
    final progress = m.isRunning
        ? 1.0
        : m.isFinishing
        ? 1 - t
        : (m.percent * .8).clamp(0.0, 1.0);
    for (int i = 0; i < letters.length; i++) {
      final data = _letters[letters[i]] ?? const <double>[];
      for (int j = 0; j < data.length; j += 4) {
        final phase = (i + j / data.length) / letters.length;
        final p = ((progress - phase * .3) / .7).clamp(0.0, 1.0);
        final alpha = m.isRunning ? .3 + .7 * math.pow(1 - (t - phase) % 1, 4) : .55 * p;
        paint.color = accentColor.withValues(alpha: alpha);
        final from = Offset(data[j], data[j + 1]);
        final to = Offset(data[j + 2], data[j + 3]);
        if (p == 1) {
          final offset = Offset(i * 62, 0);
          canvas.drawLine(from + offset, to + offset, paint);
          continue;
        }
        final center = (from + to) / 2;
        canvas.save();
        canvas.translate(
          i * 62 + center.dx + 170 * math.sin(i * 197 + j * 3) * (1 - p),
          center.dy - (1 - p) * 90,
        );
        canvas.rotate((1 - p) * math.pi);
        canvas.scale(p);
        canvas.drawLine(from - center, to - center, paint);
        canvas.restore();
      }
    }
  }
}

/// 通过山谷上方纸飞机的起飞与返航显示刷新状态。
///
/// 正常结束时会用 1600 毫秒播放返航动画，再开始回弹收起。
/// 需要等待整个界面复位时可监听 [RefreshState.none]。
class FlyRefreshHeader extends _SceneHeader {
  /// 创建纸飞机场景，以 [primaryColor] 为背景及多层山谷配色的基准。
  const FlyRefreshHeader({Color primaryColor = const Color(0xff45a7aa)})
    : super(primaryColor, period: 1600, finishDuration: const Duration(milliseconds: 1600));

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final w = size.width;
    final h = size.height;
    final p = m.percent.clamp(0.0, 1.0);
    final paint = Paint();
    for (int layer = 0; layer < 3; layer++) {
      final path = Path()..moveTo(0, h);
      final base = h - (3 - layer) * m.height * .13;
      for (int i = 0; i <= 16; i++) {
        final x = w * i / 16;
        final y = base + math.sin(i * .8 + layer * 2.3) * h * .09 + math.cos(i * 2) * 5;
        path.lineTo(x, y);
      }
      path.lineTo(w, h);
      paint.color = Color.lerp(primaryColor, const Color(0xff093447), .22 + layer * .21)!;
      canvas.drawPath(path, paint);
    }
    final travel = m.isRunning ? math.min(1.0, t * 2) : 0.0;
    final home = w * .22;
    final dx = m.isFinishing
        ? (t < .5 ? w + 24 - (w + 48) * t * 2 : -24 + (home + 24) * (t - .5) * 2)
        : home + travel * (w - home + 24);
    canvas.translate(dx, h * (.59 - .43 * travel - .27 * math.sin(_tau * t)));
    if (m.isFinishing && t < .5) canvas.scale(-1, 1);
    canvas.rotate(-math.pi * .25 * p * (1 - travel));
    canvas.scale(1 - travel * .5);
    canvas.drawPath(
      Path()
        ..moveTo(-19, -14)
        ..lineTo(20, 0)
        ..lineTo(-19, 14)
        ..lineTo(-13, 0)
        ..close(),
      paint..color = const Color(0xffffffff),
    );
    canvas.drawPath(
      Path()
        ..moveTo(-13, 0)
        ..lineTo(20, 0)
        ..lineTo(-14, 6)
        ..close(),
      paint..color = const Color(0xffafe5ee),
    );
  }
}

/// 以贝塞尔曲面、圆球和旋转圆弧呈现下拉与刷新过程。
///
/// 刷新完成后圆球落回底部，结束动画停留 800 毫秒。
class BezierCircleHeader extends _SceneHeader {
  /// 创建圆球指示器，以 [primaryColor] 指定底色、[accentColor] 指定曲面和圆球的颜色。
  const BezierCircleHeader({
    Color primaryColor = const Color(0xff11bbff),
    this.accentColor = const Color(0xffffffff),
  }) : super(primaryColor, finishDuration: const Duration(milliseconds: 800));

  /// 拖动曲面、圆球、旋转圆弧及结束波峰的颜色，默认为白色。
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final radius = m.height / 6;
    final extra = math.max(0.0, m.offset - m.height);
    final paint = Paint()..color = accentColor;
    if (!m.isRunning && !m.isFinishing) {
      canvas.drawPath(
        Path()
          ..moveTo(0, m.height)
          ..quadraticBezierTo(size.width / 2, m.height + extra * 1.6, size.width, m.height)
          ..lineTo(size.width, size.height)
          ..lineTo(0, size.height)
          ..close(),
        paint,
      );
      return;
    }
    final fall = m.isFinishing ? math.pow(t, 2).toDouble() : 0.0;
    final center = Offset(size.width / 2, size.height * (.5 + .6 * fall));
    canvas.drawCircle(center, radius, paint);
    if (m.isRunning) {
      final sweep = math.pi * (1.1 - .8 * math.cos(_tau * t));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius + 5),
        _tau * t,
        sweep,
        false,
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    } else {
      final y = size.height;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx - radius * 3, y)
          ..quadraticBezierTo(
            center.dx,
            y - radius * 3 * math.sin(math.pi * fall),
            center.dx + 3 * radius,
            y,
          )
          ..close(),
        paint,
      );
    }
  }
}

/// 随展开距离拉伸并在刷新期间收拢为圆环的水滴指示器。
///
/// 使用 [SpinnerStyle.scale]，主轴尺寸随实际位移变化。透明背景可露出下层内容。
class WaterDropHeader extends _SceneHeader {
  /// 创建水滴刷新头，分别用 [color] 和 [accentColor] 配置水滴与进度圆弧。
  const WaterDropHeader({
    this.color = const Color(0xff999999),
    this.accentColor = const Color(0xffffffff),
  }) : super(const Color(0x00000000), spinnerStyle: SpinnerStyle.scale);

  /// 水滴主体和圆形底盘的颜色，默认为灰色。
  final Color color;

  /// 圆盘上进度圆弧的颜色，默认为白色。
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final p = m.percent.clamp(0.0, 1.0);
    final center = Offset(
      size.width / 2,
      m.isRunning ? size.height / 2 : math.min(30, size.height / 2),
    );
    final paint = Paint()..color = color;
    if (!m.isRunning) {
      final bottom = Offset(center.dx, math.max(center.dy, size.height - 14));
      final r = 13 - 7 * p;
      final middle = (center.dy + bottom.dy) / 2;
      canvas.drawPath(
        Path()
          ..moveTo(center.dx - 17, center.dy)
          ..quadraticBezierTo(center.dx - r / 2, middle, bottom.dx - r, bottom.dy)
          ..arcToPoint(bottom + Offset(r, 0), radius: Radius.circular(r), clockwise: false)
          ..quadraticBezierTo(center.dx + r / 2, middle, center.dx + 17, center.dy)
          ..close(),
        paint,
      );
    }
    canvas.drawCircle(center, 17, paint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: 10),
      (m.isRunning ? t : p) * _tau,
      _tau * .78 * p,
      false,
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = accentColor,
    );
  }
}

/// 从波浪中浮出旋转圆盘的前景刷新头。
///
/// 默认使用 [SpinnerStyle.matchLayout] 并保持列表位置，结束时用 200 毫秒缩小圆盘。
/// 如需内容一起移动，可开启 [SmartRefreshLayout.enableHeaderTranslationContent]。
class WaveSwipeHeader extends _SceneHeader {
  /// 创建波浪刷新头，以 [color] 绘制波浪和圆盘，以 [accentColor] 绘制圆弧。
  const WaveSwipeHeader({
    this.color = const Color(0xff2196f3),
    this.accentColor = const Color(0xffffffff),
  }) : super(
         const Color(0x00000000),
         spinnerStyle: SpinnerStyle.matchLayout,
         translateContent: false,
         finishDuration: const Duration(milliseconds: 200),
       );

  /// 下拉时波浪和圆盘的填充颜色，默认为蓝色。
  final Color color;

  /// 随进度旋转的圆弧颜色，默认为白色。
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size, RefreshMetrics m, double t) {
    final w = size.width;
    final h = size.height;
    if (!m.isRunning && !m.isFinishing) {
      canvas.drawPath(
        Path()
          ..lineTo(0, h * .14)
          ..cubicTo(w * .38, h * .14, w * .4, h, w / 2, h)
          ..cubicTo(w * .6, h, w * .62, h * .14, w, h * .14)
          ..lineTo(w, 0)
          ..close(),
        Paint()..color = color,
      );
    }
    canvas.translate(w / 2, m.isRunning || m.isFinishing ? h / 2 : h - 20);
    if (m.isFinishing) canvas.scale(1 - t);
    canvas.drawCircle(Offset.zero, 20, Paint()..color = color);
    canvas.drawArc(
      const Rect.fromLTWH(-11, -11, 22, 22),
      t * _tau - math.pi / 2,
      _tau * .76 * m.percent.clamp(0, 1),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = accentColor
        ..strokeWidth = 2.5,
    );
  }
}
