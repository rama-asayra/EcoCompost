import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/machine_models.dart';

class MachinePainter extends CustomPainter {
  final List<bool> active;
  final int tick;
  final bool mixerOn;
  final ConveyorDirection conveyor;
  final List<String> labels;
  final TextDirection textDirection;
  final String? fontFamily;
  MachinePainter(
    this.active,
    this.tick, {
    required this.mixerOn,
    required this.conveyor,
    required this.labels,
    required this.textDirection,
    this.fontFamily,
  });
  @override
  void paint(Canvas c, Size size) {
    c.save();
    c.scale(size.width / 340, size.height / 260);
    final p = Paint();
    void rect(double x, double y, double w, double h, Color color) {
      p.color = color;
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, y, w, h),
          const Radius.circular(5),
        ),
        p,
      );
    }

    void line(
      double x,
      double y,
      double a,
      double b,
      Color color, [
      double width = 5,
    ]) {
      p.color = color;
      p.strokeWidth = width;
      c.drawLine(Offset(x, y), Offset(a, b), p);
    }

    void label(String t, double x, double y) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(color: green, fontSize: 10, fontFamily: fontFamily),
        ),
        textDirection: textDirection,
      )..layout();
      tp.paint(c, Offset(x, y));
    }

    const metal = Color(0xffb9c9bf),
        dark = Color(0xff354e45),
        beige = Color(0xffd9bf94);
    rect(14, 244, 312, 5, metal);
    line(35, 60, 35, 20, dark);
    line(35, 20, 76, 20, dark);
    rect(70, 12, 27, 18, dark);
    rect(20, 60, 118, 21, dark);
    final shift = switch (conveyor) {
      ConveyorDirection.stopped => 0,
      ConveyorDirection.forward => tick % 3,
      ConveyorDirection.reverse => -(tick % 3),
    };
    for (int i = 0; i < 9; i++) {
      p.color = metal;
      c.drawCircle(Offset(29 + i * 12.0 + shift, 70), 4, p);
    }
    line(36, 82, 36, 242, metal);
    line(119, 82, 119, 242, metal);
    rect(139, 71, 55, 66, metal);
    rect(155, 77, 24, 15, dark);
    line(167, 92, 167, active[1] ? 112 : 103, dark);
    line(149, active[1] ? 112 : 103, 185, active[1] ? 112 : 103, dark);
    rect(140, 137, 53, 43, beige);
    rect(147, 160, 39, 17, const Color(0xff9d7741));
    rect(147, 181, 40, 8, dark);
    rect(233, 48, 55, 65, beige);
    line(260, 113, 260, 166, beige, 8);
    line(260, 166, 186, 166, beige, 8);
    rect(102, 195, 191, 44, green);
    rect(114, 202, 165, 30, const Color(0xffd1e3d4));
    line(118, 217, 275, 217, dark, 3);
    for (int i = 0; i < 7; i++) {
      p.color = dark;
      p.style = PaintingStyle.stroke;
      p.strokeWidth = 2;
      c.save();
      c.translate(127 + i * 23, 217);
      c.rotate(mixerOn ? (tick % 6) * .3 : .3);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: 12, height: 25),
        p,
      );
      c.restore();
      p.style = PaintingStyle.fill;
    }
    rect(78, 205, 24, 24, dark);
    line(293, 218, 316, 218, metal, 8);
    line(316, 218, 316, 240, metal, 8);
    final dots = [
      const Offset(93, 20),
      const Offset(190, 75),
      const Offset(149, 145),
      const Offset(280, 55),
      const Offset(180, 185),
      const Offset(282, 200),
      const Offset(316, 233),
    ];
    for (int i = 0; i < 7; i++) {
      p.color = active[i] ? const Color(0xff39b76a) : Colors.grey;
      c.drawCircle(dots[i], 4, p);
    }
    label(labels[0], 20, 86);
    label(labels[1], 140, 57);
    label(labels[2], 96, 145);
    label(labels[3], 233, 34);
    label(labels[4], 175, 249);
    label(labels[5], 292, 202);
    c.restore();
  }

  @override
  bool shouldRepaint(covariant MachinePainter old) => true;
}
