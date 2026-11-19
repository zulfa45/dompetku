import 'package:flutter/material.dart';
import '../../../core/constants.dart';

class LeatherBackground extends StatelessWidget {
  final Widget child;

  const LeatherBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            AppColors.midnightDark,
            AppColors.midnightMedium,
            Color(0xFF131D33), // Deep Sapphire Leather
          ],
          stops: [0.0, 0.45, 1.0],
        ),
      ),
      child: Stack(
        children: [
          // Ambient Golden Glow halus di bagian atas belakang
          Positioned(
            top: -100,
            left: 0,
            right: 0,
            height: 300,
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.accentGold.withValues(alpha: 0.08),
                    const Color(0xFF1E3A8A).withValues(alpha: 0.15),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),

          // Garis lengkung emas halus di background (Golden Ambient Arc)
          Positioned.fill(
            child: CustomPaint(
              painter: _SubtleBackgroundArcPainter(),
            ),
          ),

          // Jahitan dompet mewah di sisi kiri dan kanan
          Positioned(
            left: 14,
            top: 0,
            bottom: 0,
            child: CustomPaint(
              size: const Size(2, double.infinity),
              painter: _LuxuryStitchPainter(),
            ),
          ),
          Positioned(
            right: 14,
            top: 0,
            bottom: 0,
            child: CustomPaint(
              size: const Size(2, double.infinity),
              painter: _LuxuryStitchPainter(),
            ),
          ),

          // Konten child
          child,
        ],
      ),
    );
  }
}

class _LuxuryStitchPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.accentGold.withValues(alpha: 0.22)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    double y = 12;
    while (y < size.height) {
      canvas.drawLine(Offset(0, y), Offset(0, y + 6), paint);
      y += 14;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _SubtleBackgroundArcPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height * 0.38),
      width: size.width * 1.5,
      height: size.height * 0.35,
    );

    final paint = Paint()
      ..color = AppColors.accentGold.withValues(alpha: 0.06)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawArc(rect, 0.2, 2.8, false, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
