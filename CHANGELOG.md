## 1.0.0

First public release.

- Wrap a list, grid or empty state in `SmartRefreshLayout` for pull-to-refresh, automatic or manual pagination and a second panel on a longer pull.
- Use `RefreshController` to start, finish or cancel an operation and stop pagination at the last page.
- Choose animated headers and footers, build custom indicators and configure Chinese or English accessibility labels.
- Try the [single-file inbox](example/main.dart) or the [interactive gallery](example/lib/main.dart). See the [English guide](README.md) or [中文文档](README.zh-CN.md) for setup and examples.

### 首个公开版本

- 为组件公开接口补充中文 Dartdoc、可执行的调用示例和本地 API 文档生成命令。
- 提供 SmartRefreshLayout、RefreshController、RefreshComponent、SmartRefreshDefaults 和 17 状态的 RefreshState。
- 支持下拉刷新、上拉加载、惯性触底、纯滚动、二楼、反向与横向列表、短列表及嵌套滚动示例。
- 提供经典头尾、Material、雷达、脉冲、虚拟组件、矢量场景和互动组件。
- 提供独立 example、组件和示例测试、性能采集入口及统一检查脚本。
- 持续动画通过画布监听重绘，复用经典头部内容，分页收起时同步滚动支持手势中断。
- 为内置绘制型头尾提供读屏文案，补充拖动、回弹和持续动画的真机性能记录。
