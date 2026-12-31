# SmartRefreshLayout examples · 示例

Run `flutter pub get` in this directory. Both examples use the local package and generate their data on the device.

| Command | Entry point | What to try |
| --- | --- | --- |
| `flutter run -t main.dart` | [Inbox](main.dart) | Scroll past the end twice to load 40 messages, then pull down to reset to 20. |
| `flutter run` | [Gallery](lib/main.dart) | Pull down on the home page, open the second panel, browse the indicators and try different scroll configurations. |

在本目录执行 `flutter pub get`，通过 `path: ../` 引入本地组件。运行 `flutter run -t main.dart` 体验单文件消息列表，或运行 `flutter run` 进入完整演示。

| 入口 | 如何体验 |
| --- | --- |
| 实战 | 首页轻拉刷新，深拉或点击横幅打开二楼。列表、网格、空页面、嵌套、切页和横向场景各自可操作。 |
| 样式 | 选择预览卡片，进入后会自动播放。右上角可重新触发，底部可观察状态和位移。 |
| 用法 | 体验同步结束、失败重试、末页、短列表、纯回弹、头尾互换和五种布局。 |

在 [demo/app.dart](lib/demo/app.dart) 查看入口，在 [demo/gallery.dart](lib/demo/gallery.dart) 查看样式配置，在 [demo/playground.dart](lib/demo/playground.dart) 查看实际接入代码。

在此目录执行 `flutter test` 运行示例测试。真机性能入口见 [benchmark](benchmark/README.md)。
