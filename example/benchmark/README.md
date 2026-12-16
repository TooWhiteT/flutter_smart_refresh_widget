# 刷新组件性能检查

2026-12-16 使用 Flutter 3.50.3、Dart 3.14.3 在 Mi 10 和 Mac M2 Pro 运行了 [profile.dart](profile.dart)。两台设备的 8 组场景中，UI 和光栅化耗时的 P95 均低于各自的单帧预算。Mi 10 分页测试记录到 3 个超预算帧，均与脚本直接跳到下一页末尾的帧号匹配。实际业务若也使用大跨度跳转，仍需关注这部分开销。

## 对照 Flutter 官方示例

| 检查项 | 本项目的处理与验证 |
| --- | --- |
| [RefreshIndicator](https://api.flutter.dev/flutter/material/RefreshIndicator-class.html) | 支持等待异步刷新完成、短列表下拉和嵌套通知筛选。内置绘制型指示器通过 `Semantics` 播报状态。同步回调手动完成、上拉加载、横向和二楼是本项目的扩展。 |
| [限制重建范围](https://docs.flutter.dev/perf/best-practices) 和 [复用子树](https://api.flutter.dev/flutter/widgets/StatefulWidget-class.html) | 内容作为 `ListenableBuilder.child` 透传并独立重绘。平移样式通过 `Transform.translate` 更新位置。经典头部复用未变化的文字和图标，同一段测试拖动中的时间格式化次数从 10 次降到 1 次。 |
| [CustomPainter](https://api.flutter.dev/flutter/rendering/CustomPainter-class.html) | 持续动画通过 `repaint` 直接通知绘制层，交互头部的分数变化单独更新。测试验证动画仍有绘制通知、画布组件实例不变、内容没有额外重绘，关闭 `TickerMode` 后停止帧回调。 |
| [ScrollPosition.animateTo](https://api.flutter.dev/flutter/widgets/ScrollPosition/animateTo.html) | 有时长的同步回弹使用一次滚动动画。按 16 ms 步长测试收起分页尾部时，滚动起止通知从 19 对降到 1 对，重新触摸可打断。完成提示为零时会等新增条目完成布局。 |

[性能回归测试](../../test/performance_test.dart) · [滚动测试](../../test/scroll_test.dart) · [指示器与语义测试](../../test/indicators_test.dart)

## 复测

在项目根目录运行检查，然后在 example 目录启动采集。用 `flutter devices` 查看设备 ID。优先使用 [Flutter 官方建议的真机 profile 模式](https://docs.flutter.dev/perf/ui-performance)，保持应用可见，采样期间不要操作列表。比较不同版本时尽量保持设备刷新率、温度和后台负载一致。

```sh
dart tool/check.dart --offline
cd example
flutter run --profile -t benchmark/profile.dart -d <device-id>
```

- 初始列表有 1000 行，使用 `ListView.builder` 按需创建，每行高 58 逻辑像素。手势由应用内的触摸事件驱动，经过命中测试、手势识别与滚动物理，不包含设备触摸硬件延迟。
- 下拉和上拉分别预热 1 次，再测 3 次完整周期。每次拖动约 450 ms，模拟请求 350 ms，等待回弹收起。分页每次追加 20 行。脚本验证每次只有 1 个回调并恢复到空闲状态。
- 为重复测试上拉，每轮先通过 `jumpTo` 将列表定位到最新末行。定位帧也计入总数，同时记录 `resetFrames` 和 `resetOverBudget`，通过引擎帧号识别。组件自身的回弹不属于脚本定位。
- 其余 6 种样式各预热 1 秒，采集持续动画 2 秒。结束后等待 500 ms 接收批量返回的 [FrameTiming](https://api.flutter.dev/flutter/scheduler/SchedulerBinding/addTimingsCallback.html)，用帧号筛选采样区间。控制台的 `SMART_REFRESH` 行和结果页均输出 JSON，耗时字段以微秒为单位。
- 帧预算按显示器报告的刷新率计算。若同一帧的 UI 或光栅化阶段任一超过预算，`overBudget` 计 1 次。`spanOverBudget` 单独统计总耗时 `totalSpan` 超预算的帧，反映延迟风险。两种计数可能重叠。P95 是本次观测的第 95 百分位，Flutter 没有为此组件设定固定的 P95 验收线。

## Mi 10 真机结果

90 Hz，预算约 11.11 ms。Android 使用 Impeller OpenGLES。表中耗时为毫秒，超预算栏按 UI 或光栅化阶段计数。

| 场景 | 帧数 | UI P95 | 光栅 P95 | 总耗时 P95 | 超预算帧 | 总耗时超预算帧 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 下拉刷新 | 391 | 2.402 | 2.044 | 5.452 | 0 | 0 |
| 上拉分页 | 387 | 3.283 | 2.211 | 6.813 | 3 | 5 |
| Classics | 179 | 1.789 | 2.229 | 6.156 | 0 | 0 |
| Material | 179 | 1.787 | 2.204 | 5.742 | 0 | 0 |
| BezierRadar | 179 | 1.743 | 2.048 | 5.495 | 0 | 0 |
| Phoenix | 179 | 1.859 | 3.040 | 6.818 | 0 | 0 |
| StoreHouse | 180 | 2.194 | 2.529 | 6.699 | 0 | 0 |
| HitBlock | 180 | 1.907 | 2.353 | 5.979 | 0 | 0 |

共 1854 帧。分页 UI 峰值为 18.506 ms。该轮 3 个定位帧全部超预算，另有 2 帧总耗时超过一帧但各阶段耗时仍在预算内。其余场景没有观察到阶段超预算帧。

## Mac M2 Pro 结果

桌面显示器报告 120 Hz，预算约 8.33 ms。共 2662 帧，UI 和光栅化阶段超预算 0 帧，总耗时超预算 1 帧。8 组场景的 UI P95 最大值为 1.040 ms，光栅化 P95 最大值为 1.606 ms。macOS 启动时 Flutter 工具报告自动置前失败，窗口仍持续产出帧并完成全部操作。这组数据仅作桌面参考。

## 如何看待前后对比

[分设备的原始汇总](results-2026-12-16.json) 保留了改动前后的各组数据，含峰值和采样时长。起始基线按系统帧时间戳截取，最终版本统一使用引擎帧号，避免 Android 上两种时间戳无法逐帧精确匹配。两次运行使用相同的交互脚本和预热时长，但采样边界及设备负载可能不同。

Mi 10 上 6 种持续动画的 UI P95 从 2.694–3.444 ms 降至 1.743–2.194 ms。完整下拉流程的 UI P95 从 1.966 ms 升到 2.402 ms，上拉从 3.745 ms 降到 3.283 ms。单次对比不能推断所有场景都有固定比例的提升。上述结果只覆盖指定设备和预热后的场景，未测 iOS 真机、低端机、冷启动、长时间内存变化或业务自定义列表。
