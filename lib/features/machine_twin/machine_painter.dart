import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/design_system/tokens.dart';
import '../../domain/machine_models.dart';
import 'twin_geometry.dart';
import 'twin_state.dart';

class MachinePainter extends CustomPainter {
  MachinePainter({
    required this.state,
    required this.selected,
    required this.motion,
    required this.materialPulse,
    required this.confirmedMaterial,
    required this.fill,
  }) : super(repaint: Listenable.merge([motion, materialPulse]));

  final TwinState state;
  final TwinComponent? selected;
  final Animation<double> motion, materialPulse;
  final Set<TwinComponent> confirmedMaterial;
  final double? fill;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(
      size.width / TwinGeometry.size.width,
      size.height / TwinGeometry.size.height,
    );
    final art = _MachineArt(canvas);
    art.backplate();
    art.materialPaths();
    art.intake();
    art.conveyor(
      state.moving(TwinComponent.conveyor) ? motion.value : 0,
      state.conveyor,
    );
    art.press(
      state.moving(TwinComponent.press) ? motion.value : 0,
      state.stage(TwinComponent.press)?.reasonCode,
      state.moving(TwinComponent.press),
    );
    art.buffer(fill);
    art.dosing(state.moving(TwinComponent.dosing) ? motion.value : null);
    art.transfer(
      state.stage(TwinComponent.transfer)?.state == OperatingState.blocked,
    );
    art.reactor(state.moving(TwinComponent.reactor) ? motion.value : 0);
    art.heating(state.moving(TwinComponent.heating) ? motion.value : null);
    art.sprayer(state.moving(TwinComponent.sprayer) ? motion.value : null);
    art.fan(state.moving(TwinComponent.fan) ? motion.value : 0);
    art.output(
      state.stage(TwinComponent.output)?.state == OperatingState.blocked,
    );

    if (state.live && materialPulse.value < 1) {
      for (final part in confirmedMaterial) {
        if (state.stage(part)?.state != OperatingState.completed) continue;
        art.material(
          part == TwinComponent.transfer
              ? _MachineArt.transferPath
              : _MachineArt.outputPath,
          materialPulse.value,
        );
      }
    }
    if (selected case final part?) {
      art.selection(TwinGeometry.footprints[part]!);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant MachinePainter old) =>
      old.state.snapshot != state.snapshot ||
      old.state.held != state.held ||
      old.selected != selected ||
      old.fill != fill ||
      old.confirmedMaterial != confirmedMaterial;
}

class _MachineArt {
  _MachineArt(this.canvas);

  final Canvas canvas;
  static const dark = EcoColors.forest;
  static const light = EcoColors.sage;
  static const trim = EcoColors.leaf;
  static const paper = EcoColors.cream;
  static const earth = EcoColors.earth;
  static const steel = Color(0xffd9e4d7);
  static const shadow = Color(0xffdce4d9);
  static const amber = Color(0xffa06a33);
  static const water = Color(0xff30766f);
  static const transferPath = [
    Offset(294, 288),
    Offset(383, 288),
    Offset(383, 352),
  ];
  static const outputPath = [
    Offset(625, 359),
    Offset(672, 359),
    Offset(691, 415),
  ];

  void shape(Path path, Color fill, {Color? edge, double width = 2}) {
    canvas.drawPath(path, Paint()..color = fill);
    if (edge != null) {
      canvas.drawPath(
        path,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  void polygon(List<Offset> points, Color fill, {Color? edge}) =>
      shape(Path()..addPolygon(points, true), fill, edge: edge);

  void box(
    double x,
    double y,
    double w,
    double h,
    Color fill, {
    double radius = 5,
    Color? edge,
  }) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, y, w, h),
      Radius.circular(radius),
    );
    canvas.drawRRect(r, Paint()..color = fill);
    if (edge != null) {
      canvas.drawRRect(
        r,
        Paint()
          ..color = edge
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  void dot(Offset point, double radius, Color color) =>
      canvas.drawCircle(point, radius, Paint()..color = color);

  void line(List<Offset> points, Color color, [double width = 3]) =>
      canvas.drawPath(
        Path()..addPolygon(points, false),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

  void arrow(
    Offset point,
    Color color, {
    bool down = false,
    bool reverse = false,
  }) {
    canvas.save();
    canvas.translate(point.dx, point.dy);
    if (down) canvas.rotate(math.pi / 2);
    if (reverse) canvas.rotate(math.pi);
    polygon(const [Offset(-7, -5), Offset(4, 0), Offset(-7, 5)], color);
    canvas.restore();
  }

  void backplate() {
    box(0, 0, 740, 460, paper, radius: 22);
    for (var x = 20; x < 740; x += 24) {
      for (var y = 20; y < 460; y += 24) {
        dot(Offset(x.toDouble(), y.toDouble()), 1, shadow);
      }
    }
    canvas.drawOval(
      const Rect.fromLTWH(37, 420, 669, 24),
      Paint()..color = shadow,
    );
    box(40, 437, 668, 6, steel, radius: 3);
  }

  void materialPaths() {
    line(
      const [
        Offset(61, 117),
        Offset(237, 117),
        Offset(237, 211),
        Offset(276, 211),
      ],
      light,
      4,
    );
    arrow(const Offset(199, 117), trim);
    arrow(const Offset(237, 190), trim, down: true);
    line(
      const [
        Offset(451, 169),
        Offset(451, 211),
        Offset(311, 211),
        Offset(311, 229),
      ],
      earth,
      4,
    );
    line(transferPath, trim, 3);
    line(outputPath, trim, 3);
  }

  void intake() {
    line(const [Offset(70, 126), Offset(70, 50), Offset(139, 50)], dark, 9);
    box(106, 38, 61, 29, dark, radius: 8);
    box(121, 61, 27, 8, trim, radius: 4);
    dot(const Offset(135, 53), 7, light);
    dot(const Offset(135, 53), 4, dark);
    polygon(const [
      Offset(128, 68),
      Offset(141, 68),
      Offset(171, 125),
      Offset(101, 125),
    ], light.withValues(alpha: .37));
    polygon(
      const [Offset(40, 91), Offset(98, 91), Offset(87, 130), Offset(51, 130)],
      steel,
      edge: dark,
    );
    line(const [Offset(42, 93), Offset(96, 93)], trim, 5);
  }

  void conveyor(double progress, ConveyorDirection direction) {
    for (final x in [52.0, 217.0]) {
      box(x, 163, 9, 269, steel);
      box(x - 5, 429, 22, 5, dark);
    }
    box(39, 127, 208, 44, dark, radius: 20);
    box(49, 134, 189, 30, trim, radius: 15);
    final signedProgress = direction == ConveyorDirection.reverse
        ? 1 - progress
        : progress;
    for (var i = 0; i < 10; i++) {
      final x = 56 + ((i * 18 + signedProgress * 18) % 171);
      line([Offset(x, 140), Offset(x + 2, 157)], light, 3);
    }
    dot(const Offset(57, 150), 9, steel);
    dot(const Offset(228, 150), 9, steel);
    if (direction != ConveyorDirection.stopped) {
      for (var i = 0; i < 3; i++) {
        dot(Offset(94 + ((signedProgress * 80 + i * 28) % 110), 132), 4, earth);
      }
    }
  }

  void press(double phase, String? operation, bool moving) {
    box(238, 85, 113, 133, dark, radius: 12);
    box(248, 94, 93, 114, steel, radius: 8);
    box(257, 118, 75, 77, paper, radius: 6, edge: trim);
    final shift = moving && operation == 'pressing'
        ? math.sin(phase * math.pi * 2).abs() * 20
        : 0.0;
    box(282, 114, 23, 39 + shift, trim);
    box(266, 148 + shift, 56, 9, dark);
    final angle = moving && operation == 'cutting' ? phase * math.pi * 2 : 0.0;
    rotor(const Offset(294, 180), 12, angle);
    line(const [Offset(262, 201), Offset(327, 201)], trim);
    polygon(
      const [
        Offset(254, 208),
        Offset(337, 208),
        Offset(317, 228),
        Offset(267, 228),
      ],
      steel,
      edge: dark,
    );
  }

  void buffer(double? fill) {
    final bin = Path()
      ..addPolygon(const [
        Offset(229, 224),
        Offset(330, 224),
        Offset(322, 308),
        Offset(240, 308),
      ], true);
    shape(bin, steel, edge: dark);
    canvas.save();
    canvas.clipPath(bin);
    if (fill != null && fill > 0) {
      final height = 76 * fill;
      box(232, 306 - height, 99, height, earth, radius: 0);
      line([Offset(232, 307 - height), Offset(330, 307 - height)], amber, 2);
    }
    canvas.restore();
    box(225, 220, 111, 10, dark);
    for (final x in [241.0, 306.0]) {
      box(x, 310, 15, 9, dark, radius: 2);
      box(x - 4, 320, 23, 4, trim, radius: 2);
    }
  }

  void dosing(double? phase) {
    box(401, 44, 132, 18, dark, radius: 6);
    polygon(
      const [
        Offset(408, 61),
        Offset(524, 61),
        Offset(512, 124),
        Offset(480, 153),
        Offset(443, 153),
        Offset(416, 123),
      ],
      earth,
      edge: dark,
    );
    line(const [Offset(430, 78), Offset(437, 116), Offset(455, 133)], steel, 4);
    box(440, 148, 42, 18, dark);
    line(
      const [
        Offset(451, 166),
        Offset(451, 211),
        Offset(314, 211),
        Offset(314, 224),
      ],
      earth,
      7,
    );
    arrow(const Offset(364, 211), amber, reverse: true);
    if (phase != null) {
      for (var i = 0; i < 4; i++) {
        dot(Offset(436 - ((phase * 110 + i * 29) % 116), 211), 3, dark);
      }
    }
  }

  void transfer(bool locked) {
    line(transferPath, steel, 17);
    line(transferPath, trim, 4);
    arrow(const Offset(372, 288), trim);
    box(343, 274, 23, 28, dark, radius: 4);
    box(349, 279, 11, 18, light, radius: 3);
    arrow(const Offset(383, 314), trim, down: true);
    if (locked) _lock(const Offset(358, 291));
  }

  void reactor(double phase) {
    box(353, 325, 285, 87, dark, radius: 38);
    box(366, 335, 246, 66, steel, radius: 28);
    box(374, 342, 220, 52, paper, radius: 22);
    line(const [Offset(385, 367), Offset(599, 367)], trim, 5);
    final points = <Offset>[
      for (var x = 388; x <= 588; x += 3)
        Offset(
          x.toDouble(),
          367 + 17 * math.sin((x - 388) * .115 - phase * math.pi * 2),
        ),
    ];
    line(points, dark, 4);
    box(604, 341, 24, 53, trim, radius: 11);
    for (final x in [391.0, 581.0]) {
      box(x, 410, 23, 15, dark, radius: 3);
      box(x - 6, 425, 35, 6, steel);
    }
  }

  void heating(double? phase) {
    for (var i = 0; i < 4; i++) {
      box(430 + i * 40, 412, 32, 10, phase == null ? earth : amber);
      if (phase != null) {
        final lift = 5 + 7 * ((phase + i / 4) % 1);
        line(
          [Offset(438 + i * 40, 413), Offset(438 + i * 40, 413 - lift)],
          amber,
          3,
        );
      }
    }
  }

  void sprayer(double? phase) {
    line(
      const [
        Offset(482, 254),
        Offset(482, 278),
        Offset(437, 278),
        Offset(437, 313),
        Offset(529, 313),
        Offset(529, 278),
        Offset(482, 278),
      ],
      water,
      5,
    );
    for (final x in [445.0, 483.0, 521.0]) {
      box(x - 5, 309, 10, 10, water);
      if (phase != null) {
        dot(Offset(x, 320 + 19 * phase), 3, water);
        dot(Offset(x - 4, 320 + 14 * ((phase + .48) % 1)), 2, water);
      }
    }
  }

  void fan(double phase) {
    line(
      const [
        Offset(606, 278),
        Offset(606, 311),
        Offset(577, 311),
        Offset(577, 325),
      ],
      steel,
      12,
    );
    dot(const Offset(606, 271), 30, dark);
    dot(const Offset(606, 271), 25, light);
    rotor(const Offset(606, 271), 19, phase * math.pi * 2);
  }

  void rotor(Offset center, double radius, double angle) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    for (var i = 0; i < 4; i++) {
      canvas.rotate(math.pi / 2);
      shape(
        Path()
          ..moveTo(1, -2)
          ..quadraticBezierTo(3, -radius, radius, -radius * .55)
          ..quadraticBezierTo(radius, -1, 1, 4)
          ..close(),
        dark,
      );
    }
    dot(Offset.zero, radius * .23, trim);
    canvas.restore();
  }

  void output(bool locked) {
    line(outputPath, steel, 17);
    line(outputPath, trim, 3);
    arrow(const Offset(680, 381), trim, down: true);
    polygon(
      const [
        Offset(663, 402),
        Offset(716, 402),
        Offset(708, 438),
        Offset(671, 438),
      ],
      earth,
      edge: dark,
    );
    line(const [Offset(662, 401), Offset(718, 401)], dark, 5);
    if (locked) _lock(const Offset(640, 350));
  }

  void _lock(Offset position) {
    box(position.dx, position.dy, 16, 15, dark, radius: 3);
    canvas.drawArc(
      Rect.fromLTWH(position.dx + 3, position.dy - 8, 10, 15),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = dark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
  }

  void material(List<Offset> points, double phase) {
    final path = Path()..addPolygon(points, false);
    final metric = path.computeMetrics().single;
    for (var i = 0; i < 4; i++) {
      final t = phase * 1.3 - i * .10;
      if (t < 0 || t > 1) continue;
      final position = metric.getTangentForOffset(t * metric.length)!.position;
      dot(position, 6, paper);
      dot(position, 4, earth);
    }
  }

  void selection(Rect footprint) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(footprint.inflate(5), const Radius.circular(12)),
      Paint()
        ..color = trim
        ..strokeWidth = 4
        ..style = PaintingStyle.stroke,
    );
  }
}
