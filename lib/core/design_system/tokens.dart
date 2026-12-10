import 'package:flutter/material.dart';

abstract final class EcoColors {
  static const forest = Color(0xff174533);
  static const leaf = Color(0xff43875b);
  static const sage = Color(0xffb8d5a7);
  static const cream = Color(0xfff5f5ef);
  static const earth = Color(0xffa48359);
  static const surface = Color(0xffffffff);
  static const ink = Color(0xff18372b);
  static const muted = Color(0xff617665);
  static const outline = Color(0xffdce4d9);
}

abstract final class EcoSpace {
  static const xxs = 4.0, xs = 8.0, sm = 12.0, md = 16.0;
  static const lg = 20.0, xl = 24.0, xxl = 32.0;
  static const radius = 18.0;
  static const maxContent = 1080.0;
}

abstract final class EcoType {
  static const screenTitle = TextStyle(
    fontSize: 28,
    height: 1.25,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation('wght', 700)],
  );
  static const section = TextStyle(
    fontSize: 21,
    height: 1.3,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation('wght', 700)],
  );
  static const card = TextStyle(
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
  );
  static const value = TextStyle(
    fontSize: 26,
    height: 1.2,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation('wght', 700)],
  );
  static const unit = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: EcoColors.muted,
  );
  static const body = TextStyle(fontSize: 15, height: 1.5);
  static const caption = TextStyle(
    fontSize: 14,
    height: 1.45,
    color: EcoColors.muted,
  );
  static const status = TextStyle(
    fontSize: 12,
    height: 1.35,
    fontWeight: FontWeight.w600,
    fontVariations: [FontVariation('wght', 600)],
  );
}

enum EcoStatus {
  active,
  completed,
  waiting,
  idle,
  warning,
  fault,
  disconnected,
  interlocked,
  unavailable,
  notInstalled,
  live,
  simulated,
  stale,
  on,
  off;

  (IconData, Color, Color) _withIcon(IconData icon) {
    final (_, foreground, background) = style;
    return (icon, foreground, background);
  }

  (IconData icon, Color foreground, Color background) get style =>
      switch (this) {
        live => completed._withIcon(Icons.sensors),
        simulated => idle._withIcon(Icons.science_outlined),
        stale => warning._withIcon(Icons.update),
        on => active._withIcon(Icons.bolt),
        off => idle._withIcon(Icons.power_settings_new),
        active => (
          Icons.play_circle_outline,
          EcoColors.forest,
          const Color(0xffe5f2e5),
        ),
        completed => (
          Icons.check_circle_outline,
          const Color(0xff254d37),
          const Color(0xffdcecd6),
        ),
        waiting => (
          Icons.schedule,
          const Color(0xff664b24),
          const Color(0xfff3ebdc),
        ),
        idle => (
          Icons.pause_circle_outline,
          const Color(0xff435249),
          const Color(0xffedf0ec),
        ),
        warning => (
          Icons.warning_amber_rounded,
          const Color(0xff714708),
          const Color(0xffffeed4),
        ),
        fault => (
          Icons.error_outline,
          const Color(0xff8a2b2b),
          const Color(0xfffbe5e1),
        ),
        disconnected => (
          Icons.cloud_off_outlined,
          const Color(0xff454962),
          const Color(0xffeeedf5),
        ),
        interlocked => (
          Icons.lock_outline,
          const Color(0xff593c25),
          const Color(0xfff2e7d9),
        ),
        unavailable => (
          Icons.remove_circle_outline,
          const Color(0xff514b59),
          const Color(0xffeeebf0),
        ),
        notInstalled => (
          Icons.extension_off_outlined,
          const Color(0xff50564c),
          const Color(0xffeef0e9),
        ),
      };
}
