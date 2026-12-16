part of 'app.dart';

class _Banner extends StatelessWidget {
  const _Banner({required this.season, required this.open});
  final int season;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '打开二楼',
    child: GestureDetector(
      onTap: open,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: CustomPaint(
          painter: _Valley(season),
          child: const SizedBox(
            height: 158,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 24, 0, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '下拉进入二楼',
                    style: TextStyle(
                      color: _ink,
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      letterSpacing: -.35,
                    ),
                  ),
                  SizedBox(height: 7),
                  Row(
                    children: [
                      Icon(Icons.south_rounded, size: 15, color: _ink),
                      SizedBox(width: 4),
                      Text('轻拉刷新，深拉展开', style: TextStyle(fontSize: 13, color: _ink)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _SecondFloor extends StatelessWidget {
  const _SecondFloor({required this.controller, required this.season});
  final RefreshController controller;
  final int season;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _Valley(season),
    child: Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          top: 12,
          right: 12,
          child: IconButton.filledTonal(
            onPressed: controller.finishTwoLevel,
            tooltip: '关闭二楼',
            icon: const Icon(Icons.close),
          ),
        ),
        const Align(
          alignment: Alignment(-.72, -.63),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '第二层',
                style: TextStyle(color: _ink, fontSize: 32, fontWeight: FontWeight.w800),
              ),
              Text('TwoLevelHeader', style: TextStyle(color: _ink, fontSize: 15)),
            ],
          ),
        ),
        const Positioned(
          bottom: 22,
          left: 0,
          right: 0,
          child: Column(
            children: [
              Icon(Icons.keyboard_double_arrow_up, color: Colors.white),
              Text('从底部上滑收起', style: TextStyle(color: Colors.white, fontSize: 14)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 由同一幅矢量插画绘制横幅、二楼和网格，刷新切换配色。
class _Valley extends CustomPainter {
  const _Valley(this.season);
  final int season;

  static const _palettes = [
    [0xffbcebea, 0xfff3f4d5, 0xff9dd8c9, 0xff69bcaf, 0xff278c89, 0xff106365, 0xff084851],
    [0xffffdec5, 0xffffefc7, 0xfff6be8e, 0xffdc9480, 0xffac696b, 0xff7c5262, 0xff4c384d],
    [0xffcddcfd, 0xffffede6, 0xffadbee8, 0xff809dd4, 0xff5776ae, 0xff385287, 0xff27395f],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final colors = _palettes[season % _palettes.length].map(Color.new).toList();
    final w = size.width;
    final h = size.height;
    final paint = Paint();
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [colors[0], colors[1]],
          stops: const [0, .76],
        ).createShader(Offset.zero & size),
    );
    canvas.drawCircle(
      Offset(.68 * w, h * .51),
      math.min(w * .11, h * .21),
      paint..color = const Color(0xfffef8d9),
    );
    for (final p in [const Offset(.62, .21), const Offset(.97, .37), const Offset(.18, .63)]) {
      final y = h * p.dy;
      final x = w * p.dx;
      paint.color = const Color(0x88ffffff);
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - 21, y, 54, 4), const Radius.circular(4)),
        paint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x - 8, y - 4, 26, 5), const Radius.circular(4)),
        paint,
      );
    }
    for (int i = 0; i < 5; i++) {
      final ridge = Path()..moveTo(0, h);
      final seed = math.Random(26 + i);
      for (int x = 0; x <= 56; x++) {
        final p = x / 56;
        final edge = (.55 - p).abs();
        final base = .75 + i * .083 - edge * (.33 + i * .08);
        final hill = math.sin(11 * p + i * 1.9) * .066 + math.cos(28 * p + i) * .018;
        final y = h * (base + hill - seed.nextDouble() * .025);
        ridge.lineTo(w * p, y);
        if (i > 1) {
          for (int j = 0; j < 4; j++) {
            final tree = h * (.005 + seed.nextDouble() * .009) * i;
            final cx = w * (x + j / 4) / 56;
            ridge
              ..lineTo(cx - tree * .21, y)
              ..lineTo(cx, y - tree)
              ..lineTo(cx + tree * .21, y);
          }
        }
      }
      ridge
        ..lineTo(w, h)
        ..close();
      canvas.drawPath(ridge, paint..color = colors[i + 2]);
      if (i == 1) {
        canvas.drawRect(Rect.fromLTWH(0, h * .77, w, h * .23), paint..color = colors[2]);
        for (int j = 0; j < 14; j++) {
          final a = Offset(
            w * (.34 + seed.nextDouble() * .36),
            h * (.78 + seed.nextDouble() * .22),
          );
          canvas.drawLine(
            a,
            a + Offset(4 + seed.nextDouble() * 18, 0),
            paint
              ..color = const Color(0x99ffffff)
              ..strokeWidth = 1,
          );
        }
      }
    }
    canvas.translate(w * .804, h * .34);
    canvas.scale(math.min(h / 160, w / 320));
    final shell = Path()
      ..moveTo(0, -30)
      ..cubicTo(33, -30, 31, 1, 15, 15)
      ..lineTo(6, 24)
      ..lineTo(-6, 24)
      ..lineTo(-15, 15)
      ..cubicTo(-31, 1, -33, -30, 0, -30);
    canvas.drawPath(shell, paint..color = const Color(0xffe9613d));
    for (final side in [1.0, -1.0]) {
      canvas.save();
      canvas.scale(side, 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, -30)
          ..cubicTo(18, -30, 21, -5, 4, 24)
          ..lineTo(1, 24)
          ..cubicTo(5, 0, 8, -24, 0, -30),
        paint..color = const Color(0xffffecc4),
      );
      canvas.drawLine(
        const Offset(5, 23),
        const Offset(3, 29),
        paint
          ..color = const Color(0xff683e38)
          ..strokeWidth = .85,
      );
      canvas.restore();
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(const Rect.fromLTWH(-4, 28, 8, 6), const Radius.circular(1.5)),
      paint..color = const Color(0xff743c31),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Valley old) => old.season != season;
}
