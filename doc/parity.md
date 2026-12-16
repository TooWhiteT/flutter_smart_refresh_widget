# SmartRefreshLayout 对照

对照基线为 [scwang90/SmartRefreshLayout 的 224db48 提交](https://github.com/scwang90/SmartRefreshLayout/tree/224db48f8af897a930b810a6b6fc55af8cef0d57)。这里记录功能和验证边界，便于继续比对 Android 原版。

| 原版模块 | Flutter 对应实现 | 核对重点 |
| --- | --- | --- |
| refresh-layout-kernel | [状态](../lib/src/refresh_state.dart)、[引擎](../lib/src/refresh_engine.dart)、[控制器](../lib/src/refresh_controller.dart) | 17 个状态、取消、互斥、自动调用、完成和末页 |
| SmartRefreshLayout / SmartUtil | [滚动容器](../lib/src/smart_refresh_layout.dart)、[运动曲线](../lib/src/motion.dart) | 指数阻尼、黏滞回弹、手动及惯性触底、反向列表、五种 SpinnerStyle |
| refresh-header-classics / refresh-footer-classics | [经典样式](../lib/src/classics.dart) | 箭头翻转、进度、时间、500 ms 完成提示、中文及英文 |
| refresh-header-radar / refresh-header-material / refresh-footer-ball | [指示器](../lib/src/indicators.dart) | 七点波浪与雷达、Material 圆环与波浪、错峰脉冲 |
| refresh-header-falsify / refresh-header-two-level | [组件协议](../lib/src/refresh_component.dart) | 虚拟头尾、二楼阈值与底部收起、进入拦截 |
| refresh-header 附加样式 | [场景](../lib/src/scenes.dart)、[图形数据](../lib/src/illustrations.dart) | BezierCircle、Delivery、DropBox、FlyRefresh、Phoenix、StoreHouse、Taurus、WaterDrop、WaveSwipe |
| 刷新期间手势交互 | [交互头](../lib/src/interactive.dart) | 原创挡板与光点收集交互，用户可自定义 interactive 组件 |

## 典型手动刷新

`none → pullDownToRefresh → releaseToRefresh → refreshReleased → refreshing → refreshFinish → none`

回拖到阈值以下松手会走 `pullDownCanceled`。手动加载走对应的上拉状态。自动加载允许惯性越界直接进入 `loading`。刷新和加载过程中用户还可以拖动，主状态保持正在执行的任务。

## 实现差异

- Flutter 通过 ScrollNotification、ScrollPhysics 与手势竞技场实现滚动协调。原生 ViewGroup、XML、View ID、CoordinatorLayout、原生 WebView 的事件分发不包含在 Dart 接口中。固定控件用 Widget 组合，命令用控制器，参数由构造函数传入。
- 经典样式上次更新时间保存在当前容器生命周期内。可通过 timeFormatter 自行显示持久化时间。默认中文，英文使用 `const RefreshStrings.english()`。
- Demo 中的部分矢量路径和字形已预转换为 Flutter Path。动画用 Flutter 时钟重新实现，未对 Android 原版逐帧或逐像素比对。互动示例采用原创的挡板和收集玩法，未移植 BattleCity 游戏。
- 示例使用本地数据和三个分类展示控件行为。Android 原 Demo 的业务页面、网络服务及每个 Activity 的布局没有逐页移植。
- [组件测试](../test) 关注状态流转、滚动位置、取消语义、生命周期和绘制异常。[示例测试](../example/test) 覆盖首页、二楼、风格预览、场景和控制器。通过这些检查不代表全部平台手感、惯性速度或所有第三方滚动组件完全一致。
