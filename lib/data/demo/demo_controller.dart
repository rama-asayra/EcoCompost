import 'dart:async';

import 'package:flutter/foundation.dart';

/// Presentation data for the preserved prototype cycle.
/// The Phase 2 simulator will publish domain machine snapshots.
class DemoFrame {
  const DemoFrame(this.tick);

  final int tick;
  int get _phase => tick % 12;
  int get completedCycles => tick ~/ 12;
  int get bufferBatch => completedCycles + 2;
  int get reactorBatch => bufferBatch - 1;

  bool get intakeActive => _phase < 4;
  bool get pressActive => _phase >= 4 && _phase < 7;
  int get pressCycle => _phase - 3;
  bool get collecting => _phase < 8;
  bool get dosing => _phase == 8 || _phase == 9;
  bool get transferring => _phase == 10;
  bool get discharging => _phase == 7;
  bool get reactorAvailable => _phase >= 8 && _phase <= 10;
  bool get mixerOn => _phase.isEven;
  double get temperature => 50 + _phase * .3;

  int get organicGrams {
    if (_phase == 11) return 0;
    if (_phase >= 8) return 1250;
    return 500 + _phase * 100;
  }

  int get sawdustTarget => (organicGrams * .2).round();
  int get sawdustGrams {
    if (_phase == 8) return 100;
    if (_phase == 9 || transferring) return 250;
    return 0;
  }

  List<bool> get active => [
    intakeActive,
    pressActive,
    collecting,
    dosing,
    transferring,
    !transferring,
    discharging,
  ];
}

class DemoController extends ChangeNotifier {
  DemoController() {
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!_running) return;
      _value = DemoFrame(_value.tick + 1);
      notifyListeners();
    });
  }

  late final Timer _timer;
  DemoFrame _value = const DemoFrame(0);
  bool _running = true;

  DemoFrame get value => _value;
  bool get running => _running;

  void setRunning(bool running) {
    _running = running;
    notifyListeners();
  }

  void reset() {
    _value = const DemoFrame(0);
    notifyListeners();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }
}
