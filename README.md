# Flutter Smart Refresh Widget

[![pub.dev](https://img.shields.io/pub/v/flutter_smart_refresh_widget.svg?label=pub.dev)](https://pub.dev/packages/flutter_smart_refresh_widget)
[![Flutter 3.47+](https://img.shields.io/badge/Flutter-3.47%2B-02569B?logo=flutter)](https://flutter.dev)
[![Apache 2.0](https://img.shields.io/badge/license-Apache_2.0-006D68)](LICENSE)

**English** · [简体中文](README.zh-CN.md)

Wrap a Flutter list or grid in `SmartRefreshLayout` to refresh on pull and load the next page at the end. A longer pull can open a second panel without leaving the current page. The package depends only on the Flutter SDK.

| Pull to refresh | Load more | Open a second panel |
| :---: | :---: | :---: |
| ![The sun spins above a town while the list refreshes](doc/screenshots/refresh.webp) | ![Three dots pulse as the grid loads its next page](doc/screenshots/load-more.webp) | ![Pull down to reveal a landscape, then swipe up to close it](doc/screenshots/two-level.webp) |

[Quick start](#quick-start) · [Pagination](#pagination) · [Second panel](#second-panel) · [Custom indicators](#custom-indicators) · [Run the examples](#run-the-examples)

## Install

Requires Flutter 3.47.0 or later and Dart 3.13.0 or later in the Dart 3 series.

```sh
flutter pub add flutter_smart_refresh_widget
```

Alternatively, add the dependency to your `pubspec.yaml` and run `flutter pub get`.

```yaml
dependencies:
  flutter_smart_refresh_widget: ^1.0.0
```

## Quick start

Pass your existing reload function to `onRefresh`. Update the list in the parent widget before the returned `Future` completes. The header then closes automatically.

```dart
import 'package:flutter/widgets.dart';
import 'package:flutter_smart_refresh_widget/flutter_smart_refresh_widget.dart';

Widget inbox(List<String> messages, Future<void> Function() reload) {
  return SmartRefreshLayout(
    header: const ClassicsHeader(strings: RefreshStrings.english()),
    onRefresh: reload,
    child: ListView.builder(
      itemCount: messages.length,
      itemBuilder: (_, i) => Text(messages[i]),
    ),
  );
}
```

For a complete app, copy [example/main.dart](example/main.dart) into `lib/main.dart`. It starts with 20 messages, loads 10 at a time and stops at 40. Pull down to reset the list. The [full gallery](example/lib/main.dart) uses `material_ui` for its interface. The single-file example only needs this package and Flutter.

The layout needs a bounded size. Inside a `Column`, wrap it in `Expanded`. Short lists and empty states also accept pulls.

## Pagination

Set `onLoadMore` to load the next page automatically when the user scrolls past the end. Set `enableAutoLoadMore: false` to wait for a pull past the footer threshold and release.

For a finite list, declare `final refresh = RefreshController();` and `int count = 20;` in your `State`. Call `refresh.dispose()` from `dispose()`. The [inbox example](example/main.dart) passes `count` to the list's `itemCount` and uses these arguments on `SmartRefreshLayout`.

```dart
controller: refresh,
footer: const ClassicsFooter(strings: RefreshStrings.english()),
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

- **Last page**  Call `finishLoadMoreWithNoMoreData()` after appending the last items. If the first page is also the last, call `finishRefreshWithNoMoreData()`. A successful refresh normally reopens pagination. A failed refresh preserves the previous flag.
- **Completion**  Async callbacks close the indicator automatically. If your callback dispatches an event synchronously, call `finishRefresh()` or `finishLoadMore()` when the result arrives. Only the first completion takes effect.
- **Errors**  A thrown error or failed future triggers the failure state. Provide `onError` to handle the error and stack trace. Otherwise Flutter reports the error.
- **Footer visibility**  An explicit `footer` also enables pagination. Use `enableLoadMore: false` to disable it, or supply a default style via `SmartRefreshDefaults`.

### Controller

A controller can be attached to one layout at a time. Omit it when you only need automatic completion. A command returning `true` means the layout accepted it. The callback determines the outcome.

| Member | Purpose |
| --- | --- |
| `autoRefresh()` / `autoLoadMore()` | Open an indicator and run the callback. Optional arguments include `delay`, `duration` and `dragRate`. |
| `autoRefreshAnimationOnly()` / `autoLoadMoreAnimationOnly()` | Show the animation until you finish it explicitly. |
| `finishRefresh(success: false)` / `finishLoadMore(success: false)` | Report a failed operation. |
| `resetNoMoreData()` | Allow more pages after changing a filter or cursor. |
| `closeHeaderOrFooter()` | Close the indicator. Cancel any outstanding HTTP request separately. |
| `openTwoLevel()` / `finishTwoLevel()` | Open or close the second panel. |
| `state` / `offset` / `metrics` | Observe the state, signed displacement and indicator snapshot with `ListenableBuilder`. |

## Second panel

Replace the header in the inbox example with `TwoLevelHeader`. Release after the ordinary threshold to refresh, or pull to 1.9 times the threshold and release to open the panel. Swipe up from the bottom sixth of the panel or tap the text to return.

```dart
header: TwoLevelHeader(
  header: const ClassicsHeader(strings: RefreshStrings.english()),
  child: ColoredBox(
    color: const Color(0xffd5f6ef),
    child: Center(
      child: GestureDetector(
        onTap: refresh.finishTwoLevel,
        child: const Text('Back to inbox'),
      ),
    ),
  ),
),
```

Set `floorRate` to change the second threshold and allow enough travel with `headerMaxDragRate`. Return `false` from `onTwoLevel` to cancel entry.

## Custom indicators

Try `PhoenixHeader` or `BezierRadarHeader` with `BallPulseFooter`, or [browse the built-in styles](doc/screenshots/styles.webp). To display your own labels, build a header from `RefreshMetrics`.

```dart
header: CustomRefreshComponent(
  spinnerStyle: SpinnerStyle.fixedBehind,
  finishDuration: const Duration(milliseconds: 400),
  builder: (context, m) {
    final label = switch (m.state) {
      RefreshState.refreshing => 'Syncing…',
      RefreshState.refreshFinish => m.success ? 'Synced' : 'Sync failed',
      RefreshState.releaseToRefresh => 'Release to sync',
      _ => 'Pull to sync',
    };
    return Center(child: Semantics(liveRegion: true, child: Text(label)));
  },
),
```

Extend `RefreshComponent` for control over initialization, dragging, release, animation and completion. Return the time to show the result from `onFinish`. Set `interactive: true` to receive pointer events during the operation.

### Language and accessibility

The default labels are Simplified Chinese. For English, pass `const RefreshStrings.english()` to the `strings` argument of each classic header and footer. For painted indicators, set `semanticsStrings` on `SmartRefreshDefaults`. You can also use this widget to share header and footer styles across a subtree. Explicit per-layout options take priority.

## Layout options

| Option | Default | Behavior |
| --- | --- | --- |
| `headerHeight` / `footerHeight` | 100 / 60 | Resting size in logical pixels |
| `headerTriggerRate` / `footerTriggerRate` | 1 / 1 | Pull distance required to trigger an action |
| `headerMaxDragRate` / `footerMaxDragRate` | 2.5 / 2.5 | Limit on indicator travel |
| `dragRate` | 0.5 | Fraction of the drag passed to the damping calculation |
| `reboundDuration` / `minimumLoadingDuration` | 300 ms / 300 ms | Rebound time and minimum time for a successful operation |
| `enableLoadMoreWhenContentNotFull` | true | Allow loading on a short list |
| `enableFooterFollowWhenNoMoreData` | false | Keep the last-page message visible at the end |
| `enableScrollContentWhenLoaded` | true | Reveal new items as the footer closes |
| `enablePureScrollMode` | false | Allow overscroll and rebound without running callbacks |
| `scrollDirection` / `reverse` | vertical / false | Match both settings on the child scroll view |

For trigger and maximum drag distances, values below 10 multiply the header or footer height. Values of 10 and above specify logical pixels. `RefreshMetrics.percent` is displacement divided by the trigger distance and can exceed 1.

For nested scrolling, use `notificationPredicate` to choose which notifications to handle, or `scrollBoundaryDecider` to restrict the edges that can trigger an action.

## Run the examples

From a checkout, run the [interactive gallery](example/README.md) with touch or mouse input. It includes grids, nested scrolling, independent tabs, horizontal and reversed lists, custom indicators, failed requests and retries. All data is local.

```sh
cd example
flutter pub get
flutter run
```

Use `flutter run -t main.dart` in the same directory for the single-file inbox. The gallery entry point is `lib/main.dart`.

### Development

The repository pins Flutter 3.50.3 with FVM. The checks also run on Flutter 3.47.9. From the repository root, run `dart tool/check.dart` for formatting, strict analysis and tests, or add `--offline` when dependencies are cached. Run `dart tool/docs.dart` and open `doc/api/index.html` for the API reference.

The [API examples](test/api_examples_test.dart) run as widget tests. See the [comparison with the Android implementation](doc/parity.md) and [frame timings](example/benchmark/README.md) for more detail in Chinese.

## License and credits

This independent Flutter port adapts the state model, motion, messages and some vector data from [SmartRefreshLayout](https://github.com/scwang90/SmartRefreshLayout/tree/224db48f8af897a930b810a6b6fc55af8cef0d57). The project structure draws on [flutter_magic_indicator](https://github.com/TooWhiteT/flutter_magic_indicator). See the [Apache 2.0 license](LICENSE) and [attribution notice](NOTICE).
