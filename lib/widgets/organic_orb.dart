import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

const Color kOrbLight = Color(0xFF7BFF99);
const Color kOrbMain = Color(0xFF19F54B);
const Color kOrbDark = Color(0xFF0BB832);

/// الكرة العضوية الخضراء: تتنفس في السكون، وتتمدد وتتموّج بحسب شدة الصوت.
class OrganicOrb extends StatefulWidget {
  const OrganicOrb({
    super.key,
    required this.levelProvider,
    required this.onTap,
  });

  /// تُستدعى في كل إطار وتعيد مستوى الصوت (0..1).
  final double Function() levelProvider;
  final VoidCallback onTap;

  @override
  State<OrganicOrb> createState() => _OrganicOrbState();
}

class _OrbFrame {
  double t = 0;
  double level = 0;
}

class _OrganicOrbState extends State<OrganicOrb>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _OrbFrame _frame = _OrbFrame();
  final ValueNotifier<int> _repaint = ValueNotifier<int>(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = elapsed;

    final target = widget.levelProvider().clamp(0.0, 1.0);
    // صعود سريع، هبوط أبطأ ليبدو الحركة سائلة.
    final k = target > _frame.level ? 0.45 : 0.12;
    _frame.level += (target - _frame.level) * k;
    _frame.t = elapsed.inMicroseconds / 1e6;
    if (dt > 0) _repaint.value++;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'uqsmbrella orb',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _OrbPainter(_frame, _repaint),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.frame, Listenable repaint) : super(repaint: repaint);

  final _OrbFrame frame;

  static const int _points = 96;

  @override
  void paint(Canvas canvas, Size size) {
    final t = frame.t;
    final level = frame.level;
    final c = size.center(Offset.zero);
    final side = size.shortestSide;

    // نصف قطر الكرة: تنفّس هادئ + تمدّد مع الصوت.
    final breath = 1.0 + 0.025 * math.sin(t * 1.4) + level * 0.16;
    final r = side * 0.26 * breath;
    final wob = 0.028 + level * 0.11;

    // --- الهالة الخارجية ---------------------------------------------------
    final haloR = r * (1.9 + level * 0.5);
    final haloRect = Rect.fromCircle(center: c, radius: haloR);
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          kOrbMain.withValues(alpha: 0.30 + 0.30 * level),
          kOrbMain.withValues(alpha: 0.10 + 0.08 * level),
          kOrbMain.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(haloRect);
    canvas.drawCircle(c, haloR, haloPaint);

    // --- شكل الكرة العضوي --------------------------------------------------
    final pts = List<Offset>.generate(_points, (i) {
      final a = 2 * math.pi * i / _points;
      final k = 1.0 +
          wob *
              (0.55 * math.sin(3 * a + t * 1.7) +
                  0.35 * math.cos(5 * a - t * 1.3) +
                  0.25 * math.sin(2 * a + t * 0.9)) +
          level * 0.05 * math.sin(7 * a + t * 5.0);
      return c + Offset(math.cos(a), math.sin(a)) * (r * k);
    });

    Offset mid(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);

    final path = Path();
    final start = mid(pts[_points - 1], pts[0]);
    path.moveTo(start.dx, start.dy);
    for (var i = 0; i < _points; i++) {
      final p = pts[i];
      final m = mid(p, pts[(i + 1) % _points]);
      path.quadraticBezierTo(p.dx, p.dy, m.dx, m.dy);
    }
    path.close();

    // توهّج تحت الجسم.
    canvas.drawPath(
      path,
      Paint()
        ..color = kOrbMain.withValues(alpha: 0.55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.28),
    );

    // --- التعبئة بتدرج شعاعي ثلاثي الألوان ----------------------------------
    final bodyRect = Rect.fromCircle(center: c, radius: r * 1.25);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.35, -0.4),
          radius: 1.0,
          colors: [kOrbLight, kOrbMain, kOrbDark],
          stops: [0.0, 0.55, 1.0],
        ).createShader(bodyRect),
    );

    // --- تأثير ثلاثي الأبعاد داخل الجسم --------------------------------------
    canvas.save();
    canvas.clipPath(path);

    // ظل داخلي أسفل اليمين.
    canvas.drawRect(
      bodyRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0.3, 0.4),
          radius: 0.95,
          colors: [Color(0x00000000), Color(0x73000000)],
          stops: [0.55, 1.0],
        ).createShader(bodyRect),
    );

    // لمعان علوي يسار.
    final hlCenter = c + Offset(-r * 0.34, -r * 0.42);
    final hlRect = Rect.fromCenter(
      center: hlCenter,
      width: r * 0.9,
      height: r * 0.62,
    );
    canvas.drawOval(
      hlRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(hlRect),
    );
    canvas.restore();

    // حافة ضوئية خفيفة.
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: 0.14),
    );
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) => true;
}
