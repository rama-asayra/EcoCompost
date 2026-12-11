import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/machine_models.dart';
import '../simulation/simulation_engine.dart';
import '../simulation/simulation_repository.dart';
import '../simulation/simulation_scenario.dart';

class SimulationController extends ChangeNotifier {
  SimulationController({
    String deviceId = SimulationEngine.deviceId,
    DeviceCapabilities capabilities = const DeviceCapabilities(),
    bool active = true,
    Map<String, dynamic>? checkpoint,
  }) : _repository = SimulationRepository(
         deviceId: deviceId,
         capabilities: capabilities,
         checkpoint: checkpoint?['engine'] is Map<String, dynamic>
             ? checkpoint!['engine'] as Map<String, dynamic>
             : null,
       ) {
    _active = active;
    if (_repository.restored) {
      running = checkpoint?['running'] != false;
      final savedSpeed = checkpoint?['speed'];
      if (savedSpeed is int && const [1, 2, 4].contains(savedSpeed)) {
        speed = savedSpeed;
      }
    }
    _heldTelemetry = _repository.restored || !active;
    snapshot = _repository.snapshot;
    _subscription = _repository.watchSnapshots(_repository.deviceId).listen((
      value,
    ) {
      snapshot = value;
      notifyListeners();
    });
    _startTimer();
  }

  final SimulationRepository _repository;
  late final StreamSubscription<MachineSnapshot> _subscription;
  StreamSubscription<CommandResult>? _commandSubscription;
  Timer? _timer;
  late MachineSnapshot snapshot;
  CommandResult? commandResult;
  bool running = true;
  late bool _active;
  late bool _heldTelemetry;
  bool get isHeld => _heldTelemetry || !running || !_active;
  bool get restored => _repository.restored;
  Map<String, dynamic> checkpoint() => {
    'running': running,
    'speed': speed,
    'engine': _repository.checkpoint(),
  };
  int speed = 1;
  int _commandSequence = 0;

  SimulationScenario get scenario => _repository.scenario;

  void _startTimer() {
    _timer?.cancel();
    if (running && _active) {
      _timer = Timer.periodic(Duration(milliseconds: 1000 ~/ speed), (_) {
        _heldTelemetry = false;
        _repository.advance();
      });
    }
  }

  void setActive(bool value) {
    if (_active == value) return;
    _active = value;
    if (!value) _heldTelemetry = true;
    _startTimer();
  }

  void setRunning(bool value) {
    running = value;
    if (!value) _heldTelemetry = true;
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
        .watchCommand(_repository.deviceId, id)
        .listen((result) {
          commandResult = result;
          notifyListeners();
        });
    unawaited(
      _repository.submitCommand(
        _repository.deviceId,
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
