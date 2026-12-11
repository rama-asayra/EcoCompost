import 'package:flutter/material.dart';

import 'tokens.dart';

enum EcoScene { growth, composter, recovery, mailbox, pairing, wifi, success }

class EcoFlowArt extends StatelessWidget {
  const EcoFlowArt(this.scene, {super.key, this.compact = false});
  final EcoScene scene;
  final bool compact;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: compact ? 230 : 440),
        child: AspectRatio(
          aspectRatio: compact ? 2.5 : 1.8,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: scene == EcoScene.success ? .92 : 1, end: 1),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 320),
            builder: (_, scale, child) =>
                Transform.scale(scale: scale, child: child),
            child: CustomPaint(
              painter: _ScenePainter(scene, Directionality.of(context)),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ScenePainter extends CustomPainter {
  const _ScenePainter(this.scene, this.direction);
  final EcoScene scene;
  final TextDirection direction;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 360, size.height / 200);
    final paint = Paint()..isAntiAlias = true;

    void box(double x, double y, double w, double h, double r, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
        paint..color = color,
      );
    }

    void circle(double x, double y, double r, Color color) {
      canvas.drawCircle(Offset(x, y), r, paint..color = color);
    }

    void stroke(List<Offset> points, Color color, [double width = 5]) {
      final path = Path()..addPolygon(points, false);
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }

    void leaf(double x, double y, double dx, double dy, Color color) {
      final path = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + dx * .1, y + dy * 1.3, x + dx, y + dy)
        ..quadraticBezierTo(x + dx * .68, y + dy * .1, x, y)
        ..close();
      canvas.drawPath(path, paint..color = color);
    }

    box(0, 0, 360, 200, 24, EcoColors.sage.withValues(alpha: .42));
    circle(308, 44, 23, EcoColors.cream);
    circle(44, 150, 15, EcoColors.cream);
    if (scene == EcoScene.growth) {
      if (direction == TextDirection.rtl) {
        canvas.translate(360, 0);
        canvas.scale(-1, 1);
      }
      box(34, 107, 64, 53, 9, EcoColors.earth);
      box(30, 103, 72, 10, 4, EcoColors.forest);
      leaf(51, 102, 35, -33, EcoColors.leaf);
      leaf(55, 106, -32, -31, EcoColors.forest);
      stroke(
        const [
          Offset(116, 127),
          Offset(137, 127),
          Offset(129, 119),
          Offset(137, 127),
          Offset(129, 135),
        ],
        EcoColors.forest,
        3,
      );
      canvas.drawArc(
        Rect.fromLTWH(146, 111, 69, 55),
        3.14,
        3.14,
        true,
        paint..color = EcoColors.earth,
      );
      circle(163, 126, 3, EcoColors.forest);
      circle(186, 121, 3, EcoColors.forest);
      stroke(
        const [
          Offset(222, 127),
          Offset(243, 127),
          Offset(235, 119),
          Offset(243, 127),
          Offset(235, 135),
        ],
        EcoColors.forest,
        3,
      );
      box(256, 119, 68, 47, 10, EcoColors.earth);
      stroke(const [Offset(289, 119), Offset(289, 49)], EcoColors.forest);
      leaf(289, 91, 39, -32, EcoColors.leaf);
      leaf(289, 105, -39, -32, EcoColors.forest);
      leaf(289, 70, 30, -36, EcoColors.leaf);
    } else if (scene == EcoScene.composter) {
      box(72, 160, 218, 7, 3, EcoColors.earth);
      box(190, 116, 91, 35, 12, EcoColors.forest);
      box(206, 124, 53, 8, 4, EcoColors.sage);
      box(136, 85, 51, 67, 8, EcoColors.leaf);
      box(141, 109, 40, 22, 5, EcoColors.cream);
      box(77, 74, 66, 14, 6, EcoColors.forest);
      for (var i = 0; i < 4; i++) {
        circle(86 + i * 15, 81, 3, EcoColors.sage);
      }
      box(79, 40, 28, 18, 4, EcoColors.forest);
      stroke(const [Offset(93, 57), Offset(93, 71)], EcoColors.leaf, 2);
      box(217, 61, 34, 38, 6, EcoColors.earth);
      stroke(const [
        Offset(234, 99),
        Offset(234, 107),
        Offset(188, 107),
      ], EcoColors.earth);
      stroke(const [
        Offset(278, 135),
        Offset(291, 135),
        Offset(291, 149),
      ], EcoColors.earth);
    } else {
      box(108, 29, 144, 142, 26, EcoColors.surface);
      final light = EcoColors.sage;
      switch (scene) {
        case EcoScene.pairing:
          for (final (x, y) in [(132.0, 51.0), (192.0, 51.0), (132.0, 111.0)]) {
            box(x, y, 35, 35, 5, EcoColors.forest);
            box(x + 7, y + 7, 21, 21, 3, light);
            box(x + 12, y + 12, 11, 11, 2, EcoColors.forest);
          }
          box(192, 111, 13, 13, 2, EcoColors.leaf);
          box(210, 129, 17, 17, 2, EcoColors.forest);
          box(119, 94, 122, 4, 2, EcoColors.earth);
        case EcoScene.wifi:
          final waves = Paint()
            ..color = EcoColors.forest
            ..style = PaintingStyle.stroke
            ..strokeWidth = 7
            ..strokeCap = StrokeCap.round;
          for (final extent in [120.0, 86.0, 52.0]) {
            canvas.drawArc(
              Rect.fromCenter(
                center: const Offset(180, 128),
                width: extent,
                height: extent,
              ),
              3.92,
              1.58,
              false,
              waves,
            );
          }
          circle(180, 129, 7, EcoColors.leaf);
        case EcoScene.success:
          circle(180, 100, 46, light);
          stroke(
            const [Offset(154, 101), Offset(173, 120), Offset(207, 82)],
            EcoColors.forest,
            8,
          );
        case EcoScene.recovery:
          circle(158, 89, 26, light);
          circle(158, 89, 12, EcoColors.forest);
          stroke(
            const [Offset(172, 107), Offset(213, 146), Offset(225, 134)],
            EcoColors.forest,
            8,
          );
        case EcoScene.mailbox:
          box(128, 70, 104, 64, 12, light);
          stroke(const [
            Offset(132, 78),
            Offset(180, 109),
            Offset(228, 78),
          ], EcoColors.forest);
          circle(222, 127, 19, EcoColors.forest);
          stroke(
            const [Offset(214, 127), Offset(220, 134), Offset(231, 121)],
            EcoColors.surface,
            3,
          );
        case EcoScene.growth || EcoScene.composter:
          break;
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScenePainter old) =>
      old.scene != scene || old.direction != direction;
}
