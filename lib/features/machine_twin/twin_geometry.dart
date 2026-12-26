import 'package:flutter/material.dart';

import 'twin_state.dart';

/// Fixed machine coordinates. Only labels and controls follow text direction.
abstract final class TwinGeometry {
  static const size = Size(740, 460);
  static const pins = <TwinComponent, Offset>{
    TwinComponent.intake: Offset(131, 59),
    TwinComponent.conveyor: Offset(80, 145),
    TwinComponent.press: Offset(290, 111),
    TwinComponent.buffer: Offset(268, 256),
    TwinComponent.dosing: Offset(493, 60),
    TwinComponent.transfer: Offset(351, 293),
    TwinComponent.reactor: Offset(494, 367),
    TwinComponent.heating: Offset(431, 420),
    TwinComponent.sprayer: Offset(482, 231),
    TwinComponent.fan: Offset(620, 236),
    TwinComponent.output: Offset(677, 376),
  };

  static const footprints = <TwinComponent, Rect>{
    TwinComponent.intake: Rect.fromLTWH(50, 30, 134, 100),
    TwinComponent.conveyor: Rect.fromLTWH(35, 124, 212, 81),
    TwinComponent.press: Rect.fromLTWH(244, 91, 102, 126),
    TwinComponent.buffer: Rect.fromLTWH(222, 214, 108, 108),
    TwinComponent.dosing: Rect.fromLTWH(408, 40, 118, 142),
    TwinComponent.transfer: Rect.fromLTWH(326, 268, 81, 67),
    TwinComponent.reactor: Rect.fromLTWH(358, 322, 275, 87),
    TwinComponent.heating: Rect.fromLTWH(376, 410, 235, 32),
    TwinComponent.sprayer: Rect.fromLTWH(423, 228, 124, 92),
    TwinComponent.fan: Rect.fromLTWH(572, 234, 75, 85),
    TwinComponent.output: Rect.fromLTWH(637, 348, 77, 95),
  };

  static Offset place(Offset point, Size viewport) => Offset(
    point.dx * viewport.width / size.width,
    point.dy * viewport.height / size.height,
  );

  static TwinComponent? hitTest(Offset position, Size viewport) {
    final point = Offset(
      position.dx * size.width / viewport.width,
      position.dy * size.height / viewport.height,
    );
    TwinComponent? closest;
    var best = double.infinity;
    for (final entry in footprints.entries) {
      if (!entry.value.contains(point)) continue;
      final distance = (point - pins[entry.key]!).distanceSquared;
      if (distance < best) {
        closest = entry.key;
        best = distance;
      }
    }
    return closest;
  }
}
