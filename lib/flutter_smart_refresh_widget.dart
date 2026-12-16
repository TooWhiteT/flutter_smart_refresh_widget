/// 为 Flutter 的滚动列表和普通内容提供下拉刷新、上拉分页与二楼交互。
///
/// 将 [SmartRefreshLayout] 放在具有有限尺寸的父组件中，并把列表传给
/// [SmartRefreshLayout.child]。最简单的用法是让 [SmartRefreshLayout.onRefresh]
/// 返回一个在数据更新后完成的 [Future]。
///
/// {@example /test/api_examples_test.dart#basic}
///
/// ## 按场景选择接口
///
/// - 首次进入页面时刷新或从按钮发起操作，使用 [RefreshController]。
/// - 分页追加数据后确认到达末页，调用 [RefreshController.finishLoadMoreWithNoMoreData]。
/// - 页面共享指示器配置，使用 [SmartRefreshDefaults]。
/// - 只需替换外观，使用 [CustomRefreshComponent] 读取 [RefreshMetrics]。
/// - 需要监听释放、开始动画或完成等阶段，继承 [RefreshComponent]。
/// - 需要继续下拉进入第二层内容，将 [TwoLevelHeader] 传给 [SmartRefreshLayout.header]。
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show DragStartBehavior;
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/widgets.dart';

part 'src/refresh_state.dart';
part 'src/refresh_controller.dart';
part 'src/refresh_component.dart';
part 'src/motion.dart';
part 'src/refresh_engine.dart';
part 'src/smart_refresh_layout.dart';
part 'src/classics.dart';
part 'src/indicators.dart';
part 'src/illustrations.dart';
part 'src/scenes.dart';
part 'src/interactive.dart';
