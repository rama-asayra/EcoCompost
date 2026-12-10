import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/machine_models.dart';
import '../simulation/simulation_engine.dart';
import '../simulation/simulation_repository.dart';
import '../simulation/simulation_scenario.dart';

class SimulationController extends ChangeNotifier {
  SimulationController() {
    snapshot = _repository.snapshot;
    _subscription = _repository
        .watchSnapshots(SimulationEngine.deviceId)
        .listen((value) {
          snapshot = value;
          notifyListeners();
        });
    _startTimer();
  }

  final _repository = SimulationRepository();
  late final StreamSubscription<MachineSnapshot> _subscription;
  StreamSubscription<CommandResult>? _commandSubscription;
  Timer? _timer;
  late MachineSnapshot snapshot;
  CommandResult? commandResult;
  bool running = true;
  int speed = 1;
  int _commandSequence = 0;

  SimulationScenario get scenario => _repository.scenario;

  void _startTimer() {
    _timer?.cancel();
    if (running) {
      _timer = Timer.periodic(
        Duration(milliseconds: 1000 ~/ speed),
        (_) => _repository.advance(),
      );
    }
  }

  void setRunning(bool value) {
    running = value;
    _startTimer();
    notifyListeners();
  }

  void setSpeed(int value) {
    speed = value;
    _startTimer();
    notifyListeners();
  }

  void reset([SimulationScenario? scenario]) {
    _commandSubscription?.cancel();
    commandResult = null;
    _repository.reset(scenario ?? this.scenario);
    _startTimer();
  }

  void retryPreparation() {
    final id = 'simulation-command-${++_commandSequence}';
    _commandSubscription?.cancel();
    _commandSubscription = _repository
        .watchCommand(SimulationEngine.deviceId, id)
        .listen((result) {
          commandResult = result;
          notifyListeners();
        });
    unawaited(
      _repository.submitCommand(
        SimulationEngine.deviceId,
        RetryPreparationCommand(id, snapshot.observedAt),
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _subscription.cancel();
    _commandSubscription?.cancel();
    _repository.dispose();
    super.dispose();
  }
}
