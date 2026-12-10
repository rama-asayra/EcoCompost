import 'package:flutter/material.dart';

import '../../core/theme.dart';

class TrendPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()
      ..color = const Color(0xffdce7df)
      ..strokeWidth = 1;
    for (int i = 1; i < 5; i++) {
      c.drawLine(
        Offset(0, s.height * i / 5),
        Offset(s.width, s.height * i / 5),
        p,
      );
    }
    final path = Path();
    final values = [.15, .25, .43, .65, .76, .82, .72, .76];
    for (int i = 0; i < values.length; i++) {
      final x = s.width * i / (values.length - 1),
          y = s.height * (1 - values[i]);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    p.color = green;
    p.strokeWidth = 3;
    p.style = PaintingStyle.stroke;
    c.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant TrendPainter old) => false;
}
