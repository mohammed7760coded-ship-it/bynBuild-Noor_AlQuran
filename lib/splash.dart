import 'dart:math';

import 'package:flutter/material.dart';

import 'main.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() {
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => const HomePage(),
        transitionsBuilder: (_, a, __, child) => FadeTransition(opacity: a, child: child),
      ));
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  double _part(double from, double to, [Curve curve = Curves.easeOut]) =>
      curve.transform(((_c.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: kDeep,
        body: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final size = min(MediaQuery.sizeOf(context).shortestSide * .6, 300.0);
            final text = _part(.35, .65);
            return Container(
              width: double.infinity,
              height: double.infinity,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                gradient: RadialGradient(radius: 1, colors: [kGreen, kDeep]),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CustomPaint(size: Size.square(size), painter: _StarPainter(_c.value)),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: text,
                      child: Transform.translate(
                        offset: Offset(0, 30 * (1 - text)),
                        child: const Text(
                          'نور القرآن',
                          style: TextStyle(color: kGold, fontSize: 40, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Opacity(
                      opacity: _part(.55, .85),
                      child: const Text(
                        '﴿ وَرَتِّلِ الْقُرْآنَ تَرْتِيلًا ﴾',
                        style: TextStyle(color: Colors.white70, fontSize: 18),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
}

class _StarPainter extends CustomPainter {
  _StarPainter(this.t);
  final double t;

  Path _star(Offset c, double r, double rotation) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final a = rotation + i * pi / 8;
      final p = c + Offset(cos(a), sin(a)) * (i.isEven ? r : r * .76);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    final draw = Curves.easeInOut.transform((t / .6).clamp(0.0, 1.0));
    final pop = Curves.easeOutBack.transform(((t - .2) / .4).clamp(0.0, 1.0));

    canvas.drawCircle(
      c,
      r * .7,
      Paint()
        ..color = kGold.withValues(alpha: .25 * draw)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
    );

    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = kGold;
    for (final (radius, rotation) in [(r * .95, t * pi / 2), (r * .74, -t * pi / 2)]) {
      for (final m in _star(c, radius, rotation).computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * draw), line);
      }
    }

    // نجوم صغيرة تدور حول الشعار
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + t * pi;
      canvas.drawCircle(c + Offset(cos(a), sin(a)) * r, 3 * draw, Paint()..color = kGold);
    }

    // الهلال
    if (pop <= 0) return;
    final moon = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: c, radius: r * .36 * pop)),
      Path()..addOval(Rect.fromCircle(center: c + Offset(r * .16, -r * .08) * pop, radius: r * .31 * pop)),
    );
    canvas.drawPath(moon, Paint()..color = kGold);
  }

  @override
  bool shouldRepaint(_StarPainter old) => old.t != t;
}
