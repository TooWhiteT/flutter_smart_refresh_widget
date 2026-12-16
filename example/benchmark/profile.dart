import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;

import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:material_ui/material_ui.dart';

/// 启动刷新性能采集程序，适合在真机的 profile 模式下运行。
void main() => runApp(const MaterialApp(home: RefreshBenchmark()));

const _cases = <(String, RefreshComponent)>[
  ('PullRefresh', ClassicsHeader()),
  ('PullLoad', ClassicsHeader()),
  ('Classics', ClassicsHeader()),
  ('Material', MaterialHeader()),
  ('BezierRadar', BezierRadarHeader()),
  ('Phoenix', PhoenixHeader()),
  ('StoreHouse', StoreHouseHeader()),
  ('HitBlock', FunGameHitBlockHeader()),
];

/// 自动执行拖动、分页和指示器动画并汇总帧耗时的测量页面。
///
/// 采集期间请保持应用可见且不要操作列表。结果会显示在页面和控制台。
class RefreshBenchmark extends StatefulWidget {
  /// 创建采集页面，首帧后自动开始预热和测量。
  const RefreshBenchmark({super.key});
  @override
  State<RefreshBenchmark> createState() => _RefreshBenchmarkState();
}

class _RefreshBenchmarkState extends State<RefreshBenchmark> {
  final _controller = RefreshController();
  final _scroll = ScrollController();
  final _binding = WidgetsBinding.instance;
  final _timings = <FrameTiming>[];
  final _results = <String>[];
  final _resetFrames = <int>{};
  int _index = 0;
  int _rows = 1000;
  int _pointer = 100;
  int _callbacks = 0;
  Completer<void>? _closed;
  bool _recording = true;

  void _stateChanged(RefreshState previous, RefreshState current) {
    if (current == RefreshState.none) {
      _closed?.complete();
      _closed = null;
    }
  }

  @override
  void initState() {
    super.initState();
    _binding.addTimingsCallback(_record);
    _binding.addPostFrameCallback((_) async {
      try {
        await _run();
      } finally {
        _stopRecording();
      }
    });
  }

  void _record(List<FrameTiming> frames) => _timings.addAll(frames);

  void _stopRecording() {
    if (!_recording) return;
    _recording = false;
    _binding.removeTimingsCallback(_record);
    _timings.clear();
  }

  int get _frame => _binding.platformDispatcher.frameData.frameNumber;
  int get _now => _binding.currentSystemFrameTimeStamp.inMicroseconds;

  Future<void> _fetch({bool more = false}) async {
    _callbacks++;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (mounted && more) setState(() => _rows += 20);
  }

  // 仅向本应用的手势分发器发送触摸事件，经过命中测试、手势竞争和列表物理。
  Future<void> _drag(bool top) async {
    final original = _scroll.offset;
    final target = top ? 0.0 : _scroll.position.maxScrollExtent;
    _scroll.jumpTo(target);
    await _binding.endOfFrame;
    if (!mounted) return;
    if (target != original) _resetFrames.add(_frame);
    final viewId = View.of(context).viewId;
    final box = _scroll.position.context.notificationContext!.findRenderObject()! as RenderBox;
    final distance = math.min(350.0, box.size.height - 40) * (top ? 1 : -1);
    final start = box.localToGlobal(box.size.center(Offset(0, -distance / 2)));
    final id = ++_pointer;
    final first = _now;
    final before = _callbacks;
    final closed = _closed = Completer<void>();
    _binding.handlePointerEvent(
      PointerDownEvent(
        viewId: viewId,
        pointer: id,
        timeStamp: _binding.currentSystemFrameTimeStamp,
        position: start,
      ),
    );
    var position = start;
    while (_now - first < 450000) {
      await _binding.endOfFrame;
      if (!mounted) return;
      final t = ((_now - first) / 450000).clamp(0.0, 1.0);
      final next = start.translate(0, distance * Curves.easeOut.transform(t));
      _binding.handlePointerEvent(
        PointerMoveEvent(
          viewId: viewId,
          pointer: id,
          timeStamp: _binding.currentSystemFrameTimeStamp,
          position: next,
          delta: next - position,
        ),
      );
      position = next;
    }
    _binding.handlePointerEvent(
      PointerUpEvent(
        viewId: viewId,
        pointer: id,
        timeStamp: _binding.currentSystemFrameTimeStamp,
        position: position,
      ),
    );
    if (_controller.state != RefreshState.none) {
      await closed.future.timeout(const Duration(seconds: 4));
    }
    if (!mounted) return;
    if (_callbacks != before + 1 || _controller.state != RefreshState.none) {
      throw StateError(
        '拖动未正常完成 ${_cases[_index].$1} ${_controller.state} '
        '视口 ${box.size} 位移 $distance 耗时 ${_now - first}µs 回调 ${_callbacks - before}',
      );
    }
  }

  Future<void> _run() async {
    // 首帧可能是没有真实 vsync 时间戳的 warm-up frame。
    await Future<void>.delayed(const Duration(seconds: 1));
    for (var i = 0; i < _cases.length; i++) {
      if (!mounted) return;
      setState(() => _index = i);
      await _binding.endOfFrame;
      if (!mounted) return;
      final drag = i < 2;
      if (drag) {
        await _drag(i == 0);
      } else {
        if (!_controller.autoRefreshAnimationOnly()) throw StateError('刷新头启动失败');
        await Future<void>.delayed(const Duration(seconds: 1));
      }
      if (!mounted) return;
      await _binding.endOfFrame;
      if (!mounted) return;
      final hz = View.of(context).display.refreshRate;
      final start = _now;
      final firstFrame = _frame;
      _timings.clear();
      _resetFrames.clear();
      if (drag) {
        for (int n = 0; n < 3 && mounted; n++) {
          await _drag(i == 0);
        }
      } else {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      if (!mounted) return;
      await _binding.endOfFrame;
      if (!mounted) return;
      final end = _now;
      final lastFrame = _frame;
      if (!drag) _controller.closeHeaderOrFooter();
      if (i == 1) _scroll.jumpTo(0);
      // 引擎按批次回传帧数据，用引擎帧号隔离预热与收起阶段。
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (!mounted) return;
      final frames = _timings
          .where((f) => f.frameNumber > firstFrame && f.frameNumber <= lastFrame)
          .toList();
      if (frames.isEmpty || hz <= 0 || firstFrame < 0) throw StateError('无有效帧或刷新率');
      final result = jsonEncode(_stats(_cases[i].$1, frames, hz, end - start, _resetFrames));
      debugPrint('SMART_REFRESH $result');
      _results.add(result);
    }
    if (mounted) setState(() => _index = _cases.length);
  }

  @override
  void dispose() {
    _stopRecording();
    _closed?.complete();
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = _index == _cases.length;
    return Scaffold(
      appBar: AppBar(title: Text(done ? '采集完成' : _cases[_index].$1)),
      body: done
          ? ListView(
              children: [
                for (final line in _results)
                  Padding(padding: const EdgeInsets.all(16), child: SelectableText(line)),
              ],
            )
          : SmartRefreshLayout(
              controller: _controller,
              header: _cases[_index].$2,
              enableAutoLoadMore: false,
              onStateChanged: _stateChanged,
              onRefresh: _fetch,
              onLoadMore: () => _fetch(more: true),
              child: ListView.builder(
                controller: _scroll,
                itemCount: _rows,
                itemExtent: 58,
                itemBuilder: (_, i) => ListTile(title: Text('Item $i')),
              ),
            ),
    );
  }
}

Map<String, Object> _stats(
  String name,
  List<FrameTiming> frames,
  double hz,
  int elapsed,
  Set<int> resets,
) {
  final budget = 1e6 / hz;
  bool slow(FrameTiming f) =>
      f.buildDuration.inMicroseconds > budget || f.rasterDuration.inMicroseconds > budget;
  final resetFrames = frames.where((f) => resets.contains(f.frameNumber));
  final ui = frames.map((f) => f.buildDuration.inMicroseconds).toList()..sort();
  final raster = frames.map((f) => f.rasterDuration.inMicroseconds).toList()..sort();
  final span = frames.map((f) => f.totalSpan.inMicroseconds).toList()..sort();
  final p95 = (frames.length * .95).ceil() - 1;
  return {
    'case': name,
    'hz': hz,
    'elapsedUs': elapsed,
    'frames': frames.length,
    'uiP95Us': ui[p95],
    'rasterP95Us': raster[p95],
    'spanP95Us': span[p95],
    'uiMaxUs': ui.last,
    'rasterMaxUs': raster.last,
    'overBudget': frames.where(slow).length,
    'resetFrames': resetFrames.length,
    'resetOverBudget': resetFrames.where(slow).length,
    'spanOverBudget': span.where((t) => t > budget).length,
  };
}
