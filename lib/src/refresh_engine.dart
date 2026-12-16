part of '../flutter_smart_refresh_widget.dart';

/// 一次只运行一个操作。代号使已经取消或卸载的 Future 无法结束后续任务。
class _RefreshEngine extends ChangeNotifier {
  _RefreshEngine(this.config, this.controller, TickerProvider vsync)
    : _motion = AnimationController.unbounded(vsync: vsync) {
    controller._attach(this);
    _motion.addListener(() {
      // 设置动画起点也会触发监听，此时没有新位移。
      if (_motion.value != offset) _move(_motion.value);
    });
  }

  SmartRefreshLayout config;
  final RefreshController controller;
  final AnimationController _motion;
  late RefreshComponent header;
  late RefreshComponent footer;
  TwoLevelHeader? get floor => header is TwoLevelHeader ? header as TwoLevelHeader : null;
  double viewport = 0;
  double screen = 0;
  double cross = .5;
  double offset = 0;
  double _drag = 0;
  void Function(double delta)? scrollContent;
  bool Function()? atEnd;
  bool _touching = false;
  bool _success = true;
  bool _busy = false;
  bool _disposed = false;
  bool _finishing = false;
  bool? _programmaticTop;
  int _generation = 0;
  Timer? _timer;
  Timer? _minimum;
  VoidCallback? _afterMinimum;
  DateTime _updated = DateTime.now();
  RefreshState state = RefreshState.none;

  bool get _canLoad =>
      config.enableLoadMore ?? (config.onLoadMore != null || config.footer != null);
  bool get _canAuto => _enabled(false) && config.enableAutoLoadMore && footer is! FalsifyHeader;
  bool get _pinned =>
      controller.noMoreData &&
      config.enableFooterFollowWhenNoMoreData &&
      _canLoad &&
      offset < 0 &&
      state == RefreshState.none;
  bool _enabled(bool top) =>
      !config.enablePureScrollMode &&
      (top ? config.enableRefresh : _canLoad && !controller.noMoreData);
  RefreshComponent component(bool top) => top ? header : footer;
  double extent(bool top) => top ? config.headerHeight : config.footerHeight;
  double _max(bool top) =>
      _resolveDistance(extent(top), top ? config.headerMaxDragRate : config.footerMaxDragRate);
  double _trigger(bool top) =>
      _resolveDistance(extent(top), top ? config.headerTriggerRate : config.footerTriggerRate);

  RefreshMetrics metrics(bool top) => RefreshMetrics(
    state: state,
    isHeader: top,
    isDragging: _touching,
    offset: math.max(0.0, top ? offset : -offset),
    height: extent(top),
    trigger: _trigger(top),
    maxDragHeight: _max(top),
    horizontalPercent: cross,
    success: _success,
    noMoreData: controller.noMoreData,
    lastUpdated: _updated,
  );

  void _notify() {
    if (_disposed) return;
    notifyListeners();
    controller._changed();
  }

  void _state(RefreshState next) {
    if (state == next || _disposed) return;
    final old = state;
    state = next;
    header.onStateChanged(old, next);
    footer.onStateChanged(old, next);
    config.onStateChanged?.call(old, next);
    _notify();
  }

  void _move(double value) {
    if (_disposed) return;
    final top = value == 0 ? offset >= 0 : value > 0;
    offset = value;
    final snapshot = metrics(top);
    component(top).onMoving(snapshot);
    config.onMoving?.call(snapshot);
    _notify();
  }

  void _animate(double end, VoidCallback done, {Duration? duration, Curve? curve}) {
    final id = _generation;
    _motion.value = offset;
    final time = duration ?? config.reboundDuration;
    if (offset == end || time == Duration.zero) {
      if (offset != end) _move(end);
      if (_valid(id)) done();
      return;
    }
    _motion.animateTo(end, duration: time, curve: curve ?? config.reboundCurve).then<void>((_) {
      if (_valid(id)) done();
    });
  }

  bool _valid(int id) => !_disposed && id == _generation;
  void _later(Duration duration, VoidCallback next) {
    _timer?.cancel();
    if (duration <= Duration.zero) {
      next();
    } else {
      _timer = Timer(duration, next);
    }
  }

  void _invalidate() {
    _generation++;
    _timer?.cancel();
    _minimum?.cancel();
    _afterMinimum = null;
    _motion.stop();
    _finishing = false;
    _programmaticTop = null;
    _drag = 0;
    _touching = false;
  }

  void _idle() {
    _invalidate();
    _busy = false;
    if (state == RefreshState.none) {
      _notify();
    } else {
      _state(RefreshState.none);
    }
  }

  /// 正常滚动不参与计算，只有边缘剩余位移或反向收回手势会进入这里。
  void pull(double delta, [ScrollMetrics? position]) {
    if (delta == 0 || viewport <= 0 || _disposed || _finishing) return;
    final running = state == RefreshState.refreshing || state == RefreshState.loading;
    if (_busy && !running ||
        state == RefreshState.refreshing && config.disableContentWhenRefresh ||
        state == RefreshState.loading && config.disableContentWhenLoading) {
      return;
    }
    if (!_touching) {
      if (_pinned && delta > 0) {
        _move(0);
      }
      final top = delta > 0;
      if (!running &&
          !_enabled(top) &&
          !config.enableOverScrollDrag &&
          !config.enablePureScrollMode &&
          !(!top && _canLoad && controller.noMoreData)) {
        return;
      }
      if (position != null && !allowed(top, position)) return;
      if (_motion.isAnimating) {
        _motion.stop();
        if (!running) {
          _state(RefreshState.none);
          _move(0);
        }
      }
      _drag = offset;
      _touching = true;
    }
    final previous = _drag;
    _drag += delta;
    if (_drag == 0 || previous * _drag < 0) {
      _drag = 0;
      _touching = false;
      _move(0);
      if (!running) _state(RefreshState.none);
      return;
    }
    final top = _drag > 0;
    final held = (running && state.isHeader == top) || (!top && (_canAuto || _pinned));
    final distance = _distance(top, _drag.abs(), held ? extent(top) : 0);
    if (!running && _enabled(top)) {
      _select(top, distance);
    }
    _move(top ? distance : -distance);
    if (!top && _canAuto && !running && !_busy) _directLoad();
  }

  double _distance(bool top, double drag, double rest) {
    if (drag <= rest) return drag;
    final range = math.max(viewport, screen * (rest > 0 ? 4 / 3 : .5)) - rest;
    return rest + _dampedOffset(drag - rest, math.max(0, _max(top) - rest), range, config.dragRate);
  }

  void _select(bool top, double distance) {
    final percent = distance / _trigger(top);
    if (!top) {
      _state(percent > 1 ? RefreshState.releaseToLoad : RefreshState.pullUpToLoad);
    } else if (floor?.enableTwoLevel == true && percent >= floor!.floorRate) {
      _state(RefreshState.releaseToTwoLevel);
    } else if (percent > (floor?.refreshRate ?? 1) && (floor?.enableRefresh ?? true)) {
      _state(RefreshState.releaseToRefresh);
    } else {
      _state(RefreshState.pullDownToRefresh);
    }
  }

  bool allowed(bool top, ScrollMetrics position) {
    if (!top &&
        !config.enableLoadMoreWhenContentNotFull &&
        position.maxScrollExtent <= position.minScrollExtent) {
      return false;
    }
    return config.scrollBoundaryDecider?.call(position, top) ?? true;
  }

  /// ScrollPhysics 在列表改变 pixels 前调用，边缘回拖只消费已经拉出的距离。
  double consume(ScrollMetrics position, double delta) {
    if (!_touching || position.axis != config.scrollDirection || _drag * delta >= 0) return delta;
    final used = delta.sign * math.min(delta.abs(), _drag.abs());
    pull(used, position);
    return delta - used;
  }

  void release({bool canceled = false}) {
    if (!_touching) return;
    _touching = false;
    _drag = 0;
    if (state == RefreshState.refreshing || state == RefreshState.loading) {
      final rest = state.isHeader ? extent(true) : -extent(false);
      final target = offset * rest < 0
          ? 0.0
          : offset.abs() > rest.abs()
          ? rest
          : offset;
      _animate(target, () {});
      return;
    }
    if (_busy) return;
    if (!canceled && state == RefreshState.releaseToTwoLevel) {
      openFloor();
    } else if (!canceled && state.isReleaseToOpening) {
      _start(state.isHeader, false);
    } else {
      if (state.isDragging) {
        _state(state.isHeader ? RefreshState.pullDownCanceled : RefreshState.pullUpCanceled);
      }
      _settle();
    }
  }

  void _settle() {
    _busy = true;
    _animate(_pinned ? -extent(false) : 0, _idle);
  }

  /// 惯性滚动到底时仅触发一次自动加载。顶部惯性越界只产生回弹。
  void fling(bool top, double velocity, ScrollMetrics position) {
    if (_busy || _touching || state != RefreshState.none || _pinned || !allowed(top, position)) {
      return;
    }
    final load = !top && _canAuto;
    if (!load && (!config.enableOverScrollBounce || _motion.isAnimating)) return;
    final rest = load ? extent(false) : 0.0;
    final curve = _BounceCurve(
      velocity: velocity,
      pixelRatio: position.devicePixelRatio,
      rest: rest,
      distance: (drag) => _distance(top, drag, rest),
    );
    if (load) {
      _directLoad(bounce: curve);
    } else if (curve.peak > 0) {
      final sign = top ? 1 : -1;
      if (_enabled(top)) {
        _state(top ? RefreshState.pullDownToRefresh : RefreshState.pullUpToLoad);
      }
      _animate(
        sign * curve.peak,
        () {
          if (state.isDragging) {
            _state(top ? RefreshState.pullDownCanceled : RefreshState.pullUpCanceled);
          }
          _animate(
            0,
            _idle,
            duration: Duration(milliseconds: 10 * curve.peak.round().clamp(30, 100)),
          );
        },
        duration: curve.duration,
        curve: curve,
      );
    }
  }

  void _directLoad({_BounceCurve? bounce}) {
    _busy = true;
    final id = ++_generation;
    _state(RefreshState.loading);
    if (!_valid(id) || _finishing) return;
    footer.onStartAnimator(metrics(false));
    if (!_valid(id) || _finishing) return;
    if (bounce != null && bounce.peak > 0) {
      _animate(
        -bounce.peak,
        () => _animate(-extent(false), () {}),
        duration: bounce.duration,
        curve: bounce,
      );
    } else if (!_touching || config.disableContentWhenLoading) {
      _animate(-extent(false), () {});
    }
    _later(config.reboundDuration, () => _invoke(false));
  }

  bool auto(bool top, Duration delay, Duration? duration, double? dragRate, bool animationOnly) {
    if (_busy ||
        _touching ||
        !_enabled(top) ||
        state != RefreshState.none ||
        (top && floor?.enableRefresh == false)) {
      return false;
    }
    _busy = true;
    final id = ++_generation;
    _programmaticTop = top;
    _later(delay, () {
      if (!_enabled(top)) return _idle();
      _state(top ? RefreshState.pullDownToRefresh : RefreshState.pullUpToLoad);
      if (!_valid(id)) return;
      final target = dragRate == null
          ? (_max(top) + _trigger(top)) / 2
          : _resolveDistance(extent(top), dragRate);
      _animate((top ? 1 : -1) * target.clamp(0, _max(top)), () {
        _state(top ? RefreshState.releaseToRefresh : RefreshState.releaseToLoad);
        if (_valid(id)) _start(top, animationOnly);
      }, duration: duration);
    });
    return true;
  }

  void _start(bool top, bool animationOnly) {
    _busy = true;
    final id = ++_generation;
    _state(top ? RefreshState.refreshReleased : RefreshState.loadReleased);
    if (!_valid(id)) return;
    final indicator = component(top);
    indicator.onReleased(metrics(top));
    if (!_valid(id)) return;
    if (indicator is FalsifyHeader) {
      _state(top ? RefreshState.refreshFinish : RefreshState.loadFinish);
      _settle();
      return;
    }
    _animate(top ? extent(true) : -extent(false), () {
      _programmaticTop = null;
      _state(top ? RefreshState.refreshing : RefreshState.loading);
      if (!_valid(id) || _finishing) return;
      indicator.onStartAnimator(metrics(top));
      if (!animationOnly && _valid(id) && !_finishing) _invoke(top);
    });
  }

  void _invoke(bool top) {
    final id = _generation;
    final callback = top ? config.onRefresh : config.onLoadMore;
    if (callback == null) {
      _later(Duration(seconds: top ? 3 : 2), () => finish(top, true, Duration.zero, null));
      return;
    }
    _minimum = Timer(config.minimumLoadingDuration, () {
      _afterMinimum?.call();
      _afterMinimum = null;
    });
    void fail(Object error, StackTrace stack) {
      if (!_valid(id) || _finishing) return;
      finish(top, false, Duration.zero, null);
      if (config.onError != null) {
        config.onError!(error, stack);
      } else {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'flutter_smart_refresh_widget',
          ),
        );
      }
    }

    try {
      final result = callback();
      if (result is Future<void>) {
        result.then<void>((_) {
          if (_valid(id) && !_finishing) finish(top, true, Duration.zero, top ? false : null);
        }, onError: fail);
      }
    } catch (error, stack) {
      fail(error, stack);
    }
  }

  bool finish(bool top, bool success, Duration delay, bool? noMore) {
    if (_finishing) return false;
    if (_programmaticTop == top ||
        state == (top ? RefreshState.refreshReleased : RefreshState.loadReleased)) {
      if (noMore != null) controller._noMore = noMore;
      return close();
    }
    if (state != (top ? RefreshState.refreshing : RefreshState.loading)) return false;
    _finishing = true;
    final id = _generation;
    _later(delay, () {
      void complete() {
        _success = success;
        _touching = false;
        _drag = 0;
        if (noMore != null) controller._noMore = noMore;
        if (success && top) _updated = DateTime.now();
        _state(top ? RefreshState.refreshFinish : RefreshState.loadFinish);
        if (!_valid(id)) return;
        final duration = component(top).onFinish(metrics(top));
        if (!_valid(id)) return;
        void retract() {
          if (!_valid(id)) return;
          final follow =
              !top &&
              controller.noMoreData &&
              config.enableFooterFollowWhenNoMoreData &&
              (atEnd?.call() ?? true);
          final sync = top
              ? config.enableScrollContentWhenRefreshed
              : config.enableScrollContentWhenLoaded;
          if (sync && !follow && offset != 0) scrollContent?.call(-offset);
          if (_valid(id)) _animate(follow ? -extent(false) : 0, _idle);
        }

        if (duration == Duration.zero &&
            !top &&
            config.enableScrollContentWhenLoaded &&
            config.reboundDuration > Duration.zero) {
          // 同一帧追加内容并结束加载时，等待列表更新 maxScrollExtent 再同步回弹。
          WidgetsBinding.instance.addPostFrameCallback((_) => retract());
        } else {
          _later(duration, retract);
        }
      }

      if (success && (_minimum?.isActive ?? false)) {
        _afterMinimum = complete;
      } else {
        complete();
      }
    });
    return true;
  }

  void nativeOffsetChanged() => notifyListeners();

  void paginationChanged() {
    if (!controller.noMoreData && offset < 0 && !_busy && !_touching) _settle();
    notifyListeners();
  }

  void hidePinnedFooter() {
    if (_pinned && !_touching) _move(0);
  }

  bool close() {
    if (state == RefreshState.twoLevel) return closeFloor();
    if (!_busy && !_touching && offset == 0) return false;
    _invalidate();
    if (state != RefreshState.none) {
      _state(state.isHeader ? RefreshState.refreshFinish : RefreshState.loadFinish);
    }
    _busy = true;
    _animate(0, _idle);
    return true;
  }

  bool openFloor() {
    final level = floor;
    if (_busy || !_enabled(true) || level == null || !level.enableTwoLevel || viewport == 0) {
      return false;
    }
    _busy = true;
    final id = ++_generation;
    _state(RefreshState.twoLevelReleased);
    if (!_valid(id)) return false;
    if (level.onTwoLevel?.call() == false) {
      _state(RefreshState.twoLevelFinish);
      _settle();
      return false;
    }
    if (!_valid(id)) return false;
    _animate(viewport, () => _state(RefreshState.twoLevel), duration: level.floorDuration);
    return true;
  }

  bool closeFloor() {
    if (state != RefreshState.twoLevel && state != RefreshState.twoLevelReleased) return false;
    _invalidate();
    _state(RefreshState.twoLevelFinish);
    _animate(0, _idle, duration: floor?.floorDuration);
    return true;
  }

  void dragFloor(double delta) {
    if (state == RefreshState.twoLevel) {
      _motion.stop();
      _move((offset + delta).clamp(0, viewport));
    }
  }

  void releaseFloor(double velocity) {
    if (state != RefreshState.twoLevel) return;
    if (velocity <= -1000 || offset <= viewport / 2) {
      closeFloor();
    } else {
      _animate(viewport, () {}, duration: floor?.floorDuration);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _invalidate();
    controller._engine = null;
    _motion.dispose();
    super.dispose();
  }
}
