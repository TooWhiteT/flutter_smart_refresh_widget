# SmartRefreshLayout 示例

在此目录运行 `flutter pub get` 和 `flutter run`。组件通过 `path: ../` 引入，所有列表数据均在本机生成。

| 入口 | 如何体验 |
| --- | --- |
| 实战 | 首页轻拉刷新，深拉或点击横幅打开二楼。列表、网格、空页面、嵌套、切页和横向场景各自可操作。 |
| 样式 | 选择预览卡片，进入后会自动播放。右上角可重新触发，底部可观察状态和位移。 |
| 用法 | 体验同步结束、失败重试、末页、短列表、纯回弹、头尾互换和五种布局。 |

在 [demo/app.dart](lib/demo/app.dart) 查看入口，在 [demo/gallery.dart](lib/demo/gallery.dart) 查看样式配置，在 [demo/playground.dart](lib/demo/playground.dart) 查看实际接入代码。

在此目录执行 `flutter test` 运行示例测试。真机性能入口见 [benchmark](benchmark/README.md)。
