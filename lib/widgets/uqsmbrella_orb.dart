import 'dart:math';
import 'package:flutter/material.dart';
import '../services/gemini_live_service.dart';

class UqsmbrellaOrb extends StatefulWidget {
  final UqsmbrellaState state;
  final double audioLevel;
  final VoidCallback onTap;

  const UqsmbrellaOrb({
    super.key,
    required this.state,
    required this.audioLevel,
    required this.onTap,
  });

  @override
  State<UqsmbrellaOrb> createState() => _UqsmbrellaOrbState();
}

class _UqsmbrellaOrbState extends State<UqsmbrellaOrb>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          return CustomPaint(
            size: const Size(240, 240),
            painter: _OrganicOrbPainter(
              time: _controller.value * 2 * pi,
              audioLevel: widget.audioLevel,
              state: widget.state,
            ),
          );
        },
      ),
    );
  }
}

class _OrganicOrbPainter extends CustomPainter {
  final double time;
  final double audioLevel;
  final UqsmbrellaState state;

  _OrganicOrbPainter({
    required this.time,
    required this.audioLevel,
    required this.state,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = size.width * 0.36 + (audioLevel * 22);

    final glowPaint = Paint()
      ..color = const Color(0xFF19F54B).withValues(alpha: 0.28 + audioLevel * 0.25)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, 32 + audioLevel * 18);

    canvas.drawCircle(center, baseRadius * 1.08, glowPaint);

    final path = Path();
    const int points = 120;
    final double morphAmp = state == UqsmbrellaState.disconnected
        ? 2.2
        : 3.5 + (audioLevel * 12.0);

    for (int i = 0; i <= points; i++) {
      final angle = (i / points) * 2 * pi;
      final wave1 = sin(angle * 3 + time * 2) * morphAmp;
      final wave2 = cos(angle * 4 - time * 3) * (morphAmp * 0.65);
      final r = baseRadius + wave1 + wave2;
      final x = center.dx + r * cos(angle);
      final y = center.dy + r * sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();

    final orbGradient = RadialGradient(
      center: const Alignment(-0.28, -0.28),
      radius: 0.95,
      colors: const [
        Color(0xFF7BFF99),
        Color(0xFF19F54B),
        Color(0xFF0BB832),
      ],
      stops: const [0.0, 0.45, 1.0],
    );

    final orbPaint = Paint()
      ..shader = orbGradient.createShader(
        Rect.fromCircle(center: center, radius: baseRadius * 1.2),
      );

    canvas.drawPath(path, orbPaint);
  }

  @override
  bool shouldRepaint(covariant _OrganicOrbPainter oldDelegate) => true;
}
