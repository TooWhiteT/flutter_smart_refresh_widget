# Flutter Smart Refresh Widget

用 Flutter 实现 [SmartRefreshLayout](https://github.com/scwang90/SmartRefreshLayout/tree/224db48f8af897a930b810a6b6fc55af8cef0d57) 的下拉刷新、上拉分页和二楼交互。组件只依赖 Flutter SDK。刷新头、加载尾和滚动内容可以分别替换。

[运行示例](#运行示例) · [快速上手](#快速上手) · [分页](#分页) · [二楼](#二楼) · [自定义组件](#自定义组件) · [原版对照和差异](doc/parity.md) · [性能实测](example/benchmark/README.md)

## 运行示例

项目使用 Dart 3.14.3 和 Flutter 3.50.3，版本在 `.fvmrc` 中锁定。根目录是组件包，应用入口在 [example/lib/main.dart](example/lib/main.dart)。

```sh
flutter pub get
cd example
flutter run
```

使用 FVM 时可以把命令中的 `flutter` 换成 `fvm flutter`。也可以在 VS Code 中选择「SmartRefreshLayout 示例」。示例使用本地数据，支持触摸和鼠标拖动。

- **实战** 首页轻拉切换风景，继续拉到二楼提示后松手进入第二层。还可以体验普通列表、图片网格、空数据、嵌套滚动、多页切换和横向刷新。
- **样式** 点击预览卡片进入独立演示。右上角可以重播，底栏显示当前状态和有符号位移。
- **用法** 手动加载、控制器、失败重试、末页、自定义组件、布局方式、固定区域、短列表、边界、反向列表、纯滚动、虚拟头尾和头尾互换。

## 快速上手

将以下本地依赖合并到宿主项目的 `pubspec.yaml`。路径相对于宿主项目，下面假设两个项目位于同一目录。示例中的 `material_ui` 用于页面外壳。

```yaml
dependencies:
  flutter:
    sdk: flutter
  flutter_smart_refresh_widget:
    path: ../flutter_smart_refresh_widget
  material_ui: ^1.1.0
```

在宿主工程执行 `flutter pub get`，将以下代码放入 `lib/main.dart` 后运行。

```dart
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';
import 'package:material_ui/material_ui.dart';

void main() => runApp(const MaterialApp(home: Feed()));

class Feed extends StatefulWidget {
  const Feed({super.key});
  @override
  State<Feed> createState() => _FeedState();
}

class _FeedState extends State<Feed> {
  final refresh = RefreshController();
  int count = 20;

  @override
  void dispose() {
    refresh.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('消息'), actions: [
      IconButton(onPressed: refresh.autoRefresh, icon: const Icon(Icons.refresh)),
    ]),
    body: SmartRefreshLayout(
      controller: refresh,
      header: const ClassicsHeader(),
      footer: const ClassicsFooter(),
      onRefresh: () async {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (mounted) setState(() => count = 20);
      },
      onLoadMore: () async {
        await Future<void>.delayed(const Duration(milliseconds: 800));
        if (!mounted) return;
        setState(() => count += 10);
        if (count >= 50) refresh.finishLoadMoreWithNoMoreData();
      },
      child: ListView.builder(
        itemCount: count,
        itemBuilder: (_, i) => ListTile(title: Text('消息 ${i + 1}')),
      ),
    ),
  );
}
```

## 分页

返回 `Future<void>` 的回调在完成时自动收起。同步回调适合已有的事件系统，需要由业务调用 `finishRefresh()` 或 `finishLoadMore()`。同一次操作只接受第一次完成指令。异步异常触发失败状态，可用 `onError: (error, stack) { ... }` 接入错误处理，未设置时交给 Flutter 的错误报告机制。

- 设置 `onLoadMore` 或显式传入 `footer` 会打开上拉加载。`enableLoadMore: false` 可以关闭它。
- 默认触底自动加载。需要上拉超过阈值再松手时，将 `enableAutoLoadMore` 设为 `false`。
- 最后一页调用 `finishLoadMoreWithNoMoreData()`。首次刷新得到空结果时可以调用 `finishRefreshWithNoMoreData()`。
- 成功刷新默认恢复分页，刷新失败保留原状态。也可以随时调用 `resetNoMoreData()`。
- 显式传入的 `RefreshController` 同一时间只能绑定一个容器，由创建者释放。不需要发命令时可省略。

| 控制器成员 | 用途 |
| --- | --- |
| `autoRefresh()` / `autoLoadMore()` | 主动展开并执行回调，可设置 `delay`、`duration`、`dragRate` |
| `autoRefreshAnimationOnly()` / `autoLoadMoreAnimationOnly()` | 仅展开动画，需主动结束 |
| `finishRefresh(success: false)` / `finishLoadMore(success: false)` | 以失败状态结束 |
| `closeHeaderOrFooter()` | 取消当前动画或任务，旧 Future 不会关闭后续刷新 |
| `openTwoLevel()` / `finishTwoLevel()` | 打开或收起二楼 |
| `state` / `offset` / `metrics` | 当前状态、位移和指示器快照，可使用 ListenableBuilder 订阅 |

控制器方法的布尔结果表示指令是否被接受。未挂载、已有互斥任务或到达末页时，相应指令会返回 `false`。取消指示器不会中断业务自己的 HTTP 请求，更新数据前仍应检查页面生命周期和请求有效性。

## 二楼

在上面的示例中把 `header` 换成以下组件。默认下拉超过普通阈值的 1.9 倍后松手进入二楼，底部六分之一区域支持上滑收起。

```dart
header: TwoLevelHeader(
  header: const ClassicsHeader(),
  child: ColoredBox(
    color: const Color(0xffd5f6ef),
    child: Center(
      child: TextButton(onPressed: refresh.finishTwoLevel, child: const Text('收起二楼')),
    ),
  ),
),
```

可以用 `onTwoLevel` 返回 `false` 拦截本次打开，用 `floorRate` 调整触发倍率。请保证最大拖动距离大于二楼触发距离。

## 自定义组件

```dart
header: CustomRefreshComponent(
  spinnerStyle: SpinnerStyle.fixedBehind,
  finishDuration: const Duration(milliseconds: 400),
  builder: (context, m) {
    final text = m.isFinishing
        ? (m.success ? '同步完成' : '同步失败')
        : m.isRunning
            ? '同步中…'
            : m.isArmed ? '松手同步' : '下拉 ${(100 * m.percent).round()}%';
    return Center(child: Text(text));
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

触发距离和最大拖动距离小于 10 时按头尾高度的倍率计算，大于等于 10 时按逻辑像素计算。进度 `percent` 等于指示器位移除以触发距离，可以大于 1。组件需要有限的布局约束，在 Column 中请用 Expanded 包裹。多层滚动时可用 `notificationPredicate` 筛选通知，或用 `scrollBoundaryDecider` 限制允许触发的边界。

## 读屏提示

内置绘制型头尾会播报下拉、刷新中、加载中、成功、失败和末页状态。可用 `SmartRefreshDefaults(semanticsStrings: const RefreshStrings.english(), child: ...)` 设置英文提示。经典样式直接使用自身的 `strings` 文案。自定义组件可在 builder 中添加 `Semantics`。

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

参考 [flutter_magic_indicator](https://github.com/TooWhiteT/flutter_magic_indicator) 组织工程。刷新状态、阻尼、中文和英文文案及部分矢量数据来自 SmartRefreshLayout。来源及授权见 [NOTICE](NOTICE) 和 [LICENSE](LICENSE)。
