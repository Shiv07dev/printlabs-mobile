// Keep SDK Material types for this repair; migrate the package separately.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class PrintArt extends StatelessWidget {
  const PrintArt({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 950),
    curve: Curves.easeOutBack,
    builder: (c, v, _) => Transform.translate(
      offset: Offset(0, 22 * (1 - v)),
      child: CustomPaint(size: const Size(150, 150), painter: PrintPainter()),
    ),
  );
}

class PrintPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c.save();
    c.scale(s.width / 150, s.height / 150);
    final p = Paint()..color = const Color(0xff234651);
    c.drawCircle(const Offset(80, 75), 68, p);
    p.color = const Color(0xff39616A);
    c.drawCircle(const Offset(80, 75), 52, p);
    p.color = const Color(0xffDDF6EC);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(43, 15, 72, 75),
        const Radius.circular(7),
      ),
      p,
    );
    p.color = const Color(0xff8ECBB9);
    for (var i = 0; i < 4; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(54, 29 + i * 9, 48 - i * 4, 3),
          const Radius.circular(2),
        ),
        p,
      );
    }
    p.color = const Color(0xff91DCC6);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(22, 56, 112, 57),
        const Radius.circular(14),
      ),
      p,
    );
    p.color = const Color(0xff173943);
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(36, 87, 84, 10),
        const Radius.circular(4),
      ),
      p,
    );
    p.color = Colors.white;
    c.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(44, 92, 68, 48),
        const Radius.circular(5),
      ),
      p,
    );
    p.color = const Color(0xff125548);
    c.drawCircle(const Offset(119, 68), 4, p);
    for (var i = 0; i < 3; i++) {
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(53, 104 + i * 8, 48 - i * 7, 3),
          const Radius.circular(2),
        ),
        p,
      );
    }
    c.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class ReferencePrinter extends StatelessWidget {
  const ReferencePrinter({super.key});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween<double>(begin: 0, end: 1),
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 850),
    curve: Curves.easeOutCubic,
    builder: (context, value, _) =>
        CustomPaint(painter: ReferencePrinterPainter(progress: value)),
  );
}

class ReferencePrinterPainter extends CustomPainter {
  ReferencePrinterPainter({this.progress = 1});
  final double progress;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 140, size.height / 140);
    final p = Paint()..color = const Color(0xff2B7765);
    canvas.drawCircle(const Offset(72, 70), 64, p);
    p.color = const Color(0xff388675);
    canvas.drawCircle(const Offset(72, 70), 49, p);
    p.color = const Color(0xff092F28).withValues(alpha: .35);
    canvas.drawOval(const Rect.fromLTWH(9, 116, 124, 17), p);
    p.color = cream;
    final paper = Path()
      ..moveTo(40, 5)
      ..lineTo(90, 5)
      ..lineTo(108, 23)
      ..lineTo(108, 69)
      ..lineTo(40, 69)
      ..close();
    canvas.drawPath(paper, p);
    p.color = orange;
    canvas.drawPath(
      Path()
        ..moveTo(90, 5)
        ..lineTo(108, 23)
        ..lineTo(90, 23)
        ..close(),
      p,
    );
    p.color = const Color(0xff99a29d);
    for (final l in [
      Rect.fromLTWH(50, 19, 28, 4),
      Rect.fromLTWH(50, 28, 46, 4),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(l, const Radius.circular(3)), p);
    }
    p.shader = const LinearGradient(
      colors: [Color(0xff204E42), Color(0xff0A3029)],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    ).createShader(const Rect.fromLTWH(9, 51, 131, 59));
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(9, 51, 131, 59),
        const Radius.circular(15),
      ),
      p,
    );
    p.shader = null;
    p.color = const Color(0xff80B6A5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(23, 61, 54, 5),
        const Radius.circular(3),
      ),
      p,
    );
    p.color = orange;
    canvas.drawCircle(const Offset(126, 68), 5, p);
    p.color = ink;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(29, 85, 90, 9),
        const Radius.circular(4),
      ),
      p,
    );
    canvas.save();
    canvas.clipRect(const Rect.fromLTWH(30, 91, 90, 49));
    canvas.translate(0, -30 * (1 - progress));
    p.color = cream;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 91, 81, 46),
        const Radius.circular(3),
      ),
      p,
    );
    p.color = const Color(0xff99a29d);
    for (final l in [
      Rect.fromLTWH(45, 103, 51, 4),
      Rect.fromLTWH(45, 114, 39, 4),
    ]) {
      canvas.drawRRect(RRect.fromRectAndRadius(l, const Radius.circular(3)), p);
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ReferencePrinterPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
