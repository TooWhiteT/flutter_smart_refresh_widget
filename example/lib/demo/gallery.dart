part of 'app.dart';

enum _Scene {
  feed,
  grid,
  empty,
  tabs,
  nested,
  horizontal,
  manual,
  error,
  lastPage,
  auto,
  bounce,
  short,
  custom,
  style,
  layout,
  fixed,
  boundary,
  swap,
  falsify,
  reverse,
}

class _Sample {
  const _Sample(
    this.mode,
    this.name,
    this.note,
    this.icon, {
    this.header,
    this.footer,
    this.height = 90,
  });
  final _Scene mode;
  final String name;
  final String note;
  final IconData icon;
  final RefreshComponent? header;
  final RefreshComponent? footer;
  final double height;

  void open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(name: '/${mode.name}/$name'),
        builder: (_) => _Playground(sample: this),
      ),
    );
  }
}

const _practice = [
  _Sample(_Scene.feed, '基础列表', '下拉刷新，滑到底部自动加载', Icons.format_list_bulleted_rounded),
  _Sample(
    _Scene.grid,
    '图片网格',
    '双列图片流和脉冲加载动画',
    Icons.grid_view_rounded,
    header: BezierRadarHeader(primaryColor: _teal),
    footer: BallPulseFooter(animatingColor: _teal),
  ),
  _Sample(_Scene.empty, '空数据页面', '列表为空时也能下拉获取数据', Icons.inbox_outlined),
  _Sample(_Scene.nested, '嵌套滚动', '折叠标题与内层列表联动', Icons.vertical_align_top_rounded),
  _Sample(_Scene.tabs, '多页切换', '横向切页，每页独立刷新', Icons.view_carousel_outlined),
  _Sample(_Scene.horizontal, '横向刷新', '右拉刷新，左拉加载', Icons.swap_horiz_rounded),
];
const _controls = [
  _Sample(_Scene.manual, '手动上拉', '超过底部阈值后松开才加载', Icons.swipe_up_rounded),
  _Sample(_Scene.auto, '控制器操作', '自动刷新、动画预览与主动结束', Icons.play_circle_outline),
  _Sample(_Scene.error, '失败与重试', '第一次请求失败，再次下拉重试', Icons.error_outline),
  _Sample(_Scene.lastPage, '没有更多数据', '加载至末页，下拉重置分页', Icons.last_page_rounded),
  _Sample(_Scene.custom, '自定义组件', '用 Builder 显示拖动进度和状态', Icons.code_rounded),
];
const _layouts = [
  _Sample(_Scene.layout, '布局模式', '切换五种 SpinnerStyle', Icons.view_agenda_outlined),
  _Sample(_Scene.fixed, '固定区域', '上方工具条不跟随列表移动', Icons.push_pin_outlined),
  _Sample(_Scene.short, '不满一屏', '控制短列表能否上拉加载', Icons.unfold_more_rounded),
  _Sample(_Scene.boundary, '滚动边界', '指定是否允许本次下拉刷新', Icons.rule_rounded),
  _Sample(_Scene.reverse, '反向列表', '底部刷新，顶部加载历史记录', Icons.flip_camera_android_outlined),
  _Sample(_Scene.bounce, '纯滚动', '只有阻尼与越界回弹', Icons.waves_rounded),
  _Sample(
    _Scene.falsify,
    '虚拟头尾',
    '跟随拉动，不触发请求',
    Icons.visibility_off_outlined,
    header: FalsifyHeader(),
    footer: FalsifyFooter(),
  ),
  _Sample(
    _Scene.swap,
    '头尾互换',
    '用三球刷新，雷达加载',
    Icons.swap_vert_rounded,
    header: BallPulseFooter(),
    footer: BezierRadarHeader(primaryColor: _teal),
  ),
];

const _styles = [
  _Sample(_Scene.style, 'Classics', '经典刷新', Icons.refresh, header: ClassicsHeader()),
  _Sample(_Scene.style, 'Material', '悬浮圆环', Icons.refresh, header: MaterialHeader()),
  _Sample(
    _Scene.style,
    'BezierRadar',
    '雷达扫描',
    Icons.refresh,
    header: BezierRadarHeader(enableHorizontalDrag: true),
  ),
  _Sample(_Scene.style, 'BallPulse', '脉冲加载', Icons.refresh, footer: BallPulseFooter()),
  _Sample(_Scene.style, 'Delivery', '降落伞快递', Icons.refresh, header: DeliveryHeader(), height: 150),
  _Sample(_Scene.style, 'DropBox', '文件盒', Icons.refresh, header: DropBoxHeader(), height: 150),
  _Sample(_Scene.style, 'Phoenix', '日出小镇', Icons.refresh, header: PhoenixHeader()),
  _Sample(_Scene.style, 'Taurus', '云端航班', Icons.refresh, header: TaurusHeader()),
  _Sample(_Scene.style, 'BezierCircle', '弹跳圆球', Icons.refresh, header: BezierCircleHeader()),
  _Sample(_Scene.style, 'WaveSwipe', '波浪下落', Icons.refresh, header: WaveSwipeHeader()),
  _Sample(
    _Scene.style,
    'FlyRefresh',
    '纸飞机',
    Icons.refresh,
    header: FlyRefreshHeader(),
    height: 130,
  ),
  _Sample(_Scene.style, 'WaterDrop', '水滴', Icons.refresh, header: WaterDropHeader()),
  _Sample(_Scene.style, 'StoreHouse', '线条文字', Icons.refresh, header: StoreHouseHeader()),
  _Sample(
    _Scene.style,
    'HitBlock',
    '上下滑动控制挡板',
    Icons.sports_esports_outlined,
    header: FunGameHitBlockHeader(),
    height: 152,
  ),
  _Sample(
    _Scene.style,
    'Catch',
    '上下滑动收集光点',
    Icons.sports_esports_outlined,
    header: FunGameCatchHeader(),
    height: 152,
  ),
  _Sample(
    _Scene.style,
    'Material Wave',
    '贝塞尔波浪',
    Icons.refresh,
    header: MaterialHeader(showBezierWave: true),
  ),
];

class _Menu extends StatelessWidget {
  const _Menu({required this.items});
  final List<_Sample> items;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    clipBehavior: Clip.antiAlias,
    borderRadius: BorderRadius.circular(18),
    child: Column(
      children: [
        for (final item in items) ...[
          if (item != items.first) const Divider(indent: 70),
          InkWell(
            onTap: () => item.open(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
              child: Row(
                children: [
                  Container(
                    height: 40,
                    width: 40,
                    decoration: BoxDecoration(
                      color: const Color(0xffe6f6f2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(item.icon, color: _teal, size: 22),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: const TextStyle(
                            color: _ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(item.note, style: const TextStyle(color: _muted, fontSize: 13)),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded, color: Color(0xff90a6a8), size: 21),
                ],
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _Styles extends StatelessWidget {
  const _Styles();
  @override
  Widget build(BuildContext context) => _Centered(
    child: LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth >= 620
            ? 3
            : box.maxWidth >= 310
            ? 2
            : 1;
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
          itemCount: _styles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 14,
            crossAxisSpacing: 14,
            mainAxisExtent: 150,
          ),
          itemBuilder: (_, i) => _StyleTile(_styles[i]),
        );
      },
    ),
  );
}

class _StyleTile extends StatelessWidget {
  const _StyleTile(this.item);
  final _Sample item;

  @override
  Widget build(BuildContext context) {
    final component = item.header ?? item.footer!;
    final top = item.header != null;
    final h = item.height;
    final metrics = RefreshMetrics(
      state: top ? RefreshState.refreshing : RefreshState.loading,
      isHeader: top,
      isDragging: false,
      offset: h,
      height: h,
      trigger: h,
      maxDragHeight: h * 2.5,
      horizontalPercent: .5,
      success: true,
      noMoreData: false,
      lastUpdated: DateTime.now(),
    );
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => item.open(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 84,
              child: ClipRect(
                child: ColoredBox(
                  color: const Color(0xffe5f0f0),
                  child: FittedBox(
                    fit: component is ClassicsHeader || component is StoreHouseHeader
                        ? BoxFit.contain
                        : BoxFit.cover,
                    child: SizedBox(
                      width: h * 3.05,
                      height: h,
                      child: IgnorePointer(child: component.build(context, metrics)),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(13, 9, 10, 0),
              child: Text(
                item.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: _ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 13, top: 2),
              child: Text(item.note, style: const TextStyle(color: _muted, fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }
}
