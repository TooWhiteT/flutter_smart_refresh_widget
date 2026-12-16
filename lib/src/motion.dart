part of '../flutter_smart_refresh_widget.dart';

/// 刷新头和加载尾默认采用的黏滞流体回弹曲线。
///
/// 对输入进度作非线性插值，并将起止点归一化到 `0` 和 `1`。
/// 可通过 [SmartRefreshLayout.reboundCurve] 替换，动画总时长由 [SmartRefreshLayout.reboundDuration] 控制。
class ViscousFluidCurve extends Curve {
  /// 创建可在多个刷新容器之间复用的回弹曲线。
  const ViscousFluidCurve();

  static double _fluid(double x) =>
      x < 1 ? x - 1 + math.exp(-x) : 1 - (1 - 1 / math.e) * math.exp(1 - x);
  static final double _normalizer = 1 / _fluid(8);

  /// 将中间进度 [t] 换算为回弹位移比例。
  ///
  /// 由 [Curve.transform] 调用。业务代码可直接使用 [Curve.transform] 计算包含两个端点的进度。
  @override
  double transformInternal(double t) => _fluid(8 * t) * _normalizer;
}

/// 保留原版的线性起步与指数衰减，位移不会超过最大拖动距离。
double _dampedOffset(double drag, double limit, double range, double rate) {
  final x = drag * rate;
  return math.min(x, limit * (1 - math.pow(100, -x / math.max(1, range))));
}

double _resolveDistance(double extent, double rate) => rate < 10 ? extent * rate : rate;

/// 反向移动先收回指示器，剩余距离才交给 Scrollable，避免列表和指示器一同跳动。
class _EdgePhysics extends ClampingScrollPhysics {
  const _EdgePhysics(this.consume, {super.parent});

  final double Function(ScrollMetrics position, double delta) consume;

  @override
  _EdgePhysics applyTo(ScrollPhysics? ancestor) =>
      _EdgePhysics(consume, parent: buildParent(ancestor));

  @override
  double applyPhysicsToUserOffset(ScrollMetrics position, double offset) =>
      super.applyPhysicsToUserOffset(position, consume(position, offset));
}

/// 按 Android BounceRunnable 的 10 ms 步长积分，再按显示器刷新率插值。
/// 直接按 Flutter 帧数衰减会导致 60 Hz 和 120 Hz 设备的弹出距离不同。
class _BounceCurve extends Curve {
  _BounceCurve({
    required double velocity,
    required double pixelRatio,
    required double rest,
    required double Function(double drag) distance,
  }) {
    double drag = 0;
    for (int i = 1; i <= 60; i++) {
      final decay = _samples.last < rest ? .95 : (rest > 0 ? .45 : .85);
      velocity *= math.pow(decay, i * 2);
      final step = velocity.abs() * .010;
      if (step * pixelRatio < 1) break;
      drag += step;
      _samples.add(distance(drag));
    }
  }

  final _samples = <double>[0];
  double get peak => _samples.last;
  Duration get duration => Duration(milliseconds: (_samples.length - 1) * 10);

  @override
  double transformInternal(double t) {
    if (peak == 0) return t;
    final progress = t * (_samples.length - 1);
    final index = progress.floor();
    final start = _samples[index];
    final end = _samples[index + 1];
    return (start + (end - start) * (progress - index)) / peak;
  }
}
