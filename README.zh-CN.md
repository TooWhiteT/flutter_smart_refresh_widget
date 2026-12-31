# Flutter Smart Refresh Widget

[![pub.dev](https://img.shields.io/pub/v/flutter_smart_refresh_widget.svg?label=pub.dev)](https://pub.dev/packages/flutter_smart_refresh_widget)
[![Flutter 3.47+](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter)](https://flutter.dev)
[![Apache 2.0](https://img.shields.io/badge/license-Apache_2.0-006D68)](LICENSE)

[English](README.md) · **简体中文**

给 Flutter 列表或网格包一层 `SmartRefreshLayout`，就能下拉刷新、触底加载下一页。继续下拉还可以展开第二层内容，也就是「二楼」。组件只依赖 Flutter SDK，刷新头和加载尾都可以替换。

| 下拉刷新 | 触底分页 | 下拉进入二楼 |
| :---: | :---: | :---: |
| ![下拉露出小镇，刷新时太阳旋转](doc/screenshots/refresh.webp) | ![滑到网格底部，三球跳动并加载下一页](doc/screenshots/load-more.webp) | ![深拉展开风景页，从底部上滑回到列表](doc/screenshots/two-level.webp) |

[快速上手](#快速上手) · [分页](#分页) · [二楼](#二楼) · [自定义组件](#自定义组件) · [运行示例](#运行示例) · [原版对照和差异](doc/parity.md) · [性能实测](example/benchmark/README.md)

## 安装

需要 Flutter 3.47.0 或更高版本，以及 Dart 3.13.0 及以上的 Dart 3.x 版本。在应用目录中运行以下命令。

```sh
flutter pub add flutter_smart_refresh_widget
```

也可以在 `pubspec.yaml` 中添加依赖，然后运行 `flutter pub get`。

```yaml
dependencies:
  flutter_smart_refresh_widget: ^1.0.0
```

## 快速上手

把已有的刷新函数传给 `onRefresh`。在 `reload` 返回的 `Future` 完成前更新父组件的数据，刷新头会在完成后自动收起。

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';

Widget inbox(List<String> messages, Future<void> Function() reload) {
  return SmartRefreshLayout(
    onRefresh: reload,
    child: ListView.builder(
      itemCount: messages.length,
      itemBuilder: (_, i) => Text(messages[i]),
    ),
  );
}
```

想直接运行时，把 [单文件示例](example/main.dart) 复制到应用的 `lib/main.dart`。列表初始有 20 条消息，每次追加 10 条，到 40 条停止。下拉刷新后恢复到 20 条。这个示例只需 Flutter 和本组件。完整演示应用另外使用 `material_ui` 搭建界面。

组件需要有限的布局空间。在 `Column` 中请用 `Expanded` 包裹。列表不足一屏、没有数据时也可以下拉刷新。

## 分页

传入 `onLoadMore` 后，滑到列表底部继续上拉或惯性越界时会自动加载。想让用户上拉超过阈值再松手加载，可以设置 `enableAutoLoadMore: false`。

列表有末页时，在页面的 `State` 中创建 `final refresh = RefreshController();` 和 `int count = 20;`，并在 `dispose()` 中释放控制器。把下面这些参数传给 `SmartRefreshLayout`，列表的 `itemCount` 使用 `count`。

```dart
controller: refresh,
footer: const ClassicsFooter(),
onRefresh: () async {
  await Future<void>.delayed(const Duration(milliseconds: 800));
  if (mounted) setState(() => count = 20);
},
onLoadMore: () async {
  await Future<void>.delayed(const Duration(milliseconds: 800));
  if (!mounted) return;
  setState(() => count += 10);
  if (count >= 40) refresh.finishLoadMoreWithNoMoreData();
},
```

- 最后一页调用 `finishLoadMoreWithNoMoreData()`。首次刷新就没有下一页时可以调用 `finishRefreshWithNoMoreData()`。成功刷新默认恢复分页，失败保留原状态。
- 异步回调完成后自动收起。同步回调适合已有的事件系统，收到结果后需调用 `finishRefresh()` 或 `finishLoadMore()`。同一次操作只接受第一次完成指令。
- 回调抛错或返回失败的 `Future` 时会显示失败状态。可用 `onError` 处理异常和堆栈，未设置时交给 Flutter 的错误报告机制。
- 显式传入 `footer` 也会开启分页。可用 `enableLoadMore: false` 关闭，或通过 `SmartRefreshDefaults` 统一设置样式。

### 控制器

一个 `RefreshController` 同一时间只能绑定一个容器，由创建者释放。只需要异步回调自动完成时可以省略控制器。

| 控制器成员 | 用途 |
| --- | --- |
| `autoRefresh()` / `autoLoadMore()` | 主动展开并执行回调，可设置 `delay`、`duration`、`dragRate` |
| `autoRefreshAnimationOnly()` / `autoLoadMoreAnimationOnly()` | 仅展开动画，需主动结束 |
| `finishRefresh(success: false)` / `finishLoadMore(success: false)` | 以失败状态结束 |
| `resetNoMoreData()` | 切换筛选条件或重置分页游标后恢复加载 |
| `closeHeaderOrFooter()` | 取消当前动画或任务，旧 Future 不会关闭后续刷新 |
| `openTwoLevel()` / `finishTwoLevel()` | 打开或收起二楼 |
| `state` / `offset` / `metrics` | 当前状态、位移和指示器快照，可使用 ListenableBuilder 订阅 |

控制器方法的布尔结果表示指令是否被接受。未挂载、已有互斥任务或到达末页时，相应指令会返回 `false`。取消指示器不会中断业务自己的 HTTP 请求，更新数据前仍应检查页面生命周期和请求有效性。

## 二楼

把单文件示例的 `header` 替换成下面的组件。超过普通阈值后松手刷新，继续下拉到阈值的 1.9 倍后松手进入二楼。从底部六分之一区域上滑，或点击文字即可返回。

```dart
header: TwoLevelHeader(
  child: ColoredBox(
    color: const Color(0xffd5f6ef),
    child: Center(
      child: GestureDetector(
        onTap: refresh.finishTwoLevel,
        child: const Text('返回列表'),
      ),
    ),
  ),
),
```

可以用 `onTwoLevel` 返回 `false` 拦截本次打开，用 `floorRate` 调整触发倍率。请保证最大拖动距离大于二楼触发距离。

## 自定义组件

可以直接组合 `PhoenixHeader`、`BezierRadarHeader` 和 `BallPulseFooter` 等[内置样式](doc/screenshots/styles.webp)，也可以用 `RefreshMetrics` 显示自定义文案。

```dart
header: CustomRefreshComponent(
  spinnerStyle: SpinnerStyle.fixedBehind,
  finishDuration: const Duration(milliseconds: 400),
  builder: (context, m) {
    final label = switch (m.state) {
      RefreshState.refreshing => '同步中…',
      RefreshState.refreshFinish => m.success ? '已同步' : '同步失败',
      RefreshState.releaseToRefresh => '松手同步',
      _ => '下拉同步',
    };
    return Center(child: Semantics(liveRegion: true, child: Text(label)));
  },
),
```

复杂动画可继承 `RefreshComponent`，覆写 `onInitialized`、`onMoving`、`onStateChanged`、`onReleased`、`onStartAnimator` 和 `onFinish`。最后一个回调返回完成提示的停留时长。需要让指示器接收操作时设置 `interactive: true`。使用 `SmartRefreshDefaults` 可为一棵 Widget 子树配置默认头尾，页面参数优先。

## 常用参数

| 参数 | 默认值 | 行为 |
| --- | --- | --- |
| `headerHeight` / `footerHeight` | 100 / 60 | 指示器停留高度，单位为逻辑像素 |
| `headerTriggerRate` / `footerTriggerRate` | 1 / 1 | 触发距离 |
| `headerMaxDragRate` / `footerMaxDragRate` | 2.5 / 2.5 | 最大拖动距离 |
| `dragRate` | 0.5 | 手势距离转为阻尼计算输入的比例 |
| `reboundDuration` / `minimumLoadingDuration` | 300 ms / 300 ms | 回弹时长与正常成功请求的最短展示时长 |
| `enableLoadMoreWhenContentNotFull` | true | 短列表也可上拉 |
| `enableFooterFollowWhenNoMoreData` | false | 已位于末尾时保留末页提示 |
| `enableScrollContentWhenLoaded` | true | 加载尾收起时同步列表位置，露出新增内容 |
| `enablePureScrollMode` | false | 只显示越界位移和回弹 |
| `scrollDirection` / `reverse` | vertical / false | 与内部滚动列表的方向设置保持一致 |

触发距离和最大拖动距离小于 10 时按头尾高度的倍率计算，大于等于 10 时按逻辑像素计算。进度 `percent` 等于指示器位移除以触发距离，可以大于 1。多层滚动时可用 `notificationPredicate` 筛选通知，或用 `scrollBoundaryDecider` 限制允许触发的边界。

## 读屏提示

默认文案为简体中文。内置绘制型头尾会播报下拉、刷新中、加载中、成功、失败和末页状态。可用 `SmartRefreshDefaults(semanticsStrings: const RefreshStrings.english(), child: ...)` 设置英文提示。经典样式直接使用自身的 `strings` 文案。自定义组件可在 builder 中添加 `Semantics`。

## 运行示例

下载仓库后，从根目录进入 `example` 运行[完整演示](example/lib/main.dart)。在同一目录运行 `flutter run -t main.dart` 可以单独体验[消息列表示例](example/main.dart)。

```sh
cd example
flutter pub get
flutter run
```

项目通过 `.fvmrc` 锁定 Flutter 3.50.3 和随附的 Dart 3.14.3，也在 Flutter 3.47.9 和 Dart 3.13.7 上执行了检查。使用 FVM 时可以把命令中的 `flutter` 换成 `fvm flutter`。也可以在 VS Code 中选择「SmartRefreshLayout 示例」。示例使用本地数据，支持触摸和鼠标拖动。

- **实战** 首页轻拉切换风景，继续拉到二楼提示后松手进入第二层。还可以体验普通列表、图片网格、空数据、嵌套滚动、多页切换和横向刷新。
- **样式** 点击预览卡片进入独立演示。右上角可以重播，底栏显示当前状态和有符号位移。
- **用法** 手动加载、控制器、失败重试、末页、自定义组件、布局方式、固定区域、短列表、边界、反向列表、纯滚动、虚拟头尾和头尾互换。

## API 文档

在 IDE 中悬停查看类、构造参数、控制器方法和回调的中文说明。要在本地浏览完整文档，在项目根目录运行以下命令。

```sh
dart tool/docs.dart
```

打开 `doc/api/index.html` 进入文档首页。控制器的启动、提前结束、末页与二楼操作见 `RefreshController`。手势边界、阈值与默认值见 `SmartRefreshLayout`。自定义指示器的调用顺序和快照字段见 `RefreshComponent` 与 `RefreshMetrics`。页面中的调用示例取自 `test/api_examples_test.dart`，随组件测试执行。

## 开发检查

```sh
dart tool/check.dart
# 已有依赖缓存时
dart tool/check.dart --offline
```

脚本依次解析依赖、校验格式、执行严格静态分析，并运行组件和示例测试。真机帧耗时采集见 [example/benchmark](example/benchmark/README.md)。

## 来源

参考 [flutter_magic_indicator](https://github.com/TooWhiteT/flutter_magic_indicator) 组织工程。刷新状态、阻尼、中文和英文文案及部分矢量数据来自 [SmartRefreshLayout](https://github.com/scwang90/SmartRefreshLayout/tree/224db48f8af897a930b810a6b6fc55af8cef0d57)。来源及授权见 [NOTICE](NOTICE) 和 [LICENSE](LICENSE)。
