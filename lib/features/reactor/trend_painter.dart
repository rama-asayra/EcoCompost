import 'package:flutter/material.dart';

import '../../core/theme.dart';
import '../../domain/machine_models.dart';

class TrendPainter extends CustomPainter {
  TrendPainter(this.samples);

  final List<SensorSample> samples;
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
    final values = samples.map((sample) => sample.value).nonNulls.toList()
      ..sort();
    if (values.isEmpty) return;
    final minimum = values.first - 1;
    final range = values.last - minimum + 1;
    final start = samples.first.observedAt;
    final duration = samples.last.observedAt.difference(start).inMilliseconds;
    var connected = false;
    p.color = green;
    for (final sample in samples) {
      final value = sample.value;
      if (value == null) {
        connected = false;
        continue;
      }
      final x = duration == 0
          ? s.width / 2
          : s.width *
                sample.observedAt.difference(start).inMilliseconds /
                duration;
      final y = s.height * (1 - (value - minimum) / range);
      if (connected) {
        path.lineTo(x, y);
      } else {
        path.moveTo(x, y);
        c.drawCircle(Offset(x, y), 2, p);
      }
      connected = true;
    }
    p.color = green;
    p.strokeWidth = 3;
    p.style = PaintingStyle.stroke;
    c.drawPath(path, p);
  }

  @override
  bool shouldRepaint(covariant TrendPainter old) => old.samples != samples;
}
