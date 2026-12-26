import 'package:flutter/material.dart';

class TrendPainter extends CustomPainter {
  const TrendPainter({
    required this.series,
    required this.start,
    required this.end,
    required this.minimum,
    required this.maximum,
    required this.references,
    this.interval,
  });

  final List<({List<({DateTime at, double? value})> points, Color color})>
  series;
  final DateTime start, end;
  final Duration? interval;
  final double minimum, maximum;
  final List<double> references;

  double _y(double value, double height) =>
      height * (1 - (value - minimum) / (maximum - minimum));

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()..color = const Color(0xffdce7df);
    for (var i = 0; i <= 4; i++) {
      final y = size.height * i / 4;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    final reference = Paint()
      ..color = const Color(0xff84623e)
      ..strokeWidth = 1.5;
    for (final limit in references) {
      final y = _y(limit, size.height);
      for (var x = 0.0; x < size.width - 6; x += 12) {
        canvas.drawLine(Offset(x, y), Offset(x + 6, y), reference);
      }
    }

    final duration = end.difference(start).inMilliseconds;
    for (final line in series) {
      final paint = Paint()
        ..color = line.color
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round;
      Offset? previous;
      DateTime? last;
      for (final point in line.points) {
        if (last != null &&
            interval != null &&
            point.at.difference(last) > interval!) {
          previous = null;
        }
        last = point.at;
        final value = point.value;
        if (value == null) {
          previous = null;
          continue;
        }
        final x = duration == 0
            ? size.width / 2
            : size.width * point.at.difference(start).inMilliseconds / duration;
        final position = Offset(x, _y(value, size.height));
        if (previous != null) {
          canvas.drawLine(previous, position, paint);
        } else {
          canvas.drawCircle(position, 3, paint);
        }
        previous = position;
      }
    }
  }

  @override
  bool shouldRepaint(covariant TrendPainter old) =>
      interval != old.interval ||
      series != old.series ||
      start != old.start ||
      end != old.end ||
      minimum != old.minimum ||
      maximum != old.maximum ||
      references != old.references;
}
