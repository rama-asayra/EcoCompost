import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/machine_models.dart';
import '../../domain/machine_repository.dart';
import '../mock/demo_preferences.dart';
import 'batch_archive.dart';
import 'notification_store.dart';
import '../simulation/simulation_engine.dart';
import '../simulation/simulation_repository.dart';
import '../simulation/simulation_scenario.dart';

class SimulationController extends ChangeNotifier {
  SimulationController({
    String deviceId = SimulationEngine.deviceId,
    DeviceCapabilities capabilities = const DeviceCapabilities(),
    bool active = true,
    Map<String, dynamic>? checkpoint,
    DemoPreferences? archivePreferences,
    String? archiveOwnerId,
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
    archiveRunId = checkpoint?['archiveRunId'] as String? ?? _newRunId();
    notifications = NotificationStore(
      owner: archiveOwnerId ?? 'demo',
      device: deviceId,
      preferences: archivePreferences,
    );
    notifications.addListener(_notificationsChanged);
    notifications.record(archiveRunId, snapshot);
    unawaited(notifications.load());
    if (archivePreferences != null && archiveOwnerId != null) {
      archive = BatchArchive(
        archivePreferences,
        ownerId: archiveOwnerId,
        deviceId: deviceId,
      );
      _archiveBuffer.add((archiveRunId, snapshot));
      unawaited(_loadArchive());
    }
    _subscription = _repository.watchSnapshots(_repository.deviceId).listen((
      value,
    ) {
      snapshot = value;
      notifications.record(archiveRunId, value);
      _recordArchive(value);
      notifyListeners();
    });
    _startTimer();
  }

  late final NotificationStore notifications;
  void _notificationsChanged() {
    if (!_disposed) notifyListeners();
  }

  final SimulationRepository _repository;
  late final StreamSubscription<MachineSnapshot> _subscription;
  StreamSubscription<CommandResult>? _commandSubscription;
  Timer? _timer;
  late MachineSnapshot snapshot;
  BatchArchive? archive;
  late String archiveRunId;
  bool archiveFailed = false;
  bool _disposed = false;
  final _archiveBuffer = <(String, MachineSnapshot)>[];
  bool _loadingArchive = false;
  static int _runSequence = 0;
  static String _newRunId() =>
      '${DateTime.now().toUtc().microsecondsSinceEpoch}-${_runSequence++}';

  Future<void> _loadArchive() async {
    if (_loadingArchive) return;
    _loadingArchive = true;
    try {
      await archive!.load();
      while (_archiveBuffer.isNotEmpty) {
        final item = _archiveBuffer.first;
        await archive!.record(item.$1, item.$2);
        _archiveBuffer.removeAt(0);
      }
      for (final entry in archive!.entries) {
        notifications.record(
          entry['run'] as String,
          MachineSnapshot(
            deviceId: snapshot.deviceId,
            source: DataSource.simulated,
            observedAt: snapshot.observedAt,
            subsystems: const {},
            events: (entry['events'] as Map).values.map(
              SimulationArchiveCodec.readEvent,
            ),
            alerts: (entry['alerts'] as Map).values.map(
              SimulationArchiveCodec.readAlert,
            ),
          ),
        );
      }
      archiveFailed = false;
    } catch (_) {
      archiveFailed = true;
    }
    _loadingArchive = false;
    if (!_disposed) notifyListeners();
  }

  Future<void> retryArchive() async {
    if (archive == null) return;
    if (!archive!.loaded || _archiveBuffer.isNotEmpty) {
      await _loadArchive();
      return;
    }
    try {
      await archive!.retry();
      archiveFailed = false;
    } catch (_) {
      archiveFailed = true;
    }
    if (!_disposed) notifyListeners();
  }

  void _recordArchive(MachineSnapshot value) {
    final target = archive;
    if (target == null) return;
    if (!target.loaded || _loadingArchive || _archiveBuffer.isNotEmpty) {
      _archiveBuffer.add((archiveRunId, value));
      if (!_loadingArchive) unawaited(_loadArchive());
      return;
    }
    unawaited(
      target
          .record(archiveRunId, value)
          .then((_) {
            archiveFailed = false;
            if (!_disposed) notifyListeners();
          })
          .catchError((Object _) {
            archiveFailed = true;
            if (!_disposed) notifyListeners();
          }),
    );
  }

  CommandResult? commandResult;
  ControlCommand? controlCommand;

  /// Dismiss presentation only; recorded command evidence remains in history.
  void dismissControlFeedback() {
    if (controlPending) return;
    controlCommand = null;
    commandResult = null;
    notifyListeners();
  }

  bool running = true;
  late bool _active;
  late bool _heldTelemetry;
  bool get isHeld => _heldTelemetry || !running || !_active;
  bool get restored => _repository.restored;
  Map<String, dynamic> checkpoint() => {
    'running': running,
    'speed': speed,
    'engine': _repository.checkpoint(),
    'archiveRunId': archiveRunId,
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
    controlCommand = null;
    _repository.failPending();
    archiveRunId = _newRunId();
    _repository.reset(scenario ?? this.scenario);
    _startTimer();
  }

  bool get controlPending =>
      commandResult?.status == CommandStatus.requested ||
      commandResult?.status == CommandStatus.acknowledged;

  void requestControl({
    OperatingMode? mode,
    ActuatorKind? actuator,
    ActuatorPosition? position,
  }) {
    if (controlPending) return;
    final id =
        'simulation-command-$archiveRunId-${DateTime.now().toUtc().microsecondsSinceEpoch}-${++_commandSequence}';
    _commandSubscription?.cancel();
    final command = mode != null
        ? ControlCommand.mode(id, snapshot.observedAt, mode)
        : ControlCommand.actuator(id, snapshot.observedAt, actuator, position);
    controlCommand = command;
    commandResult = null;
    _commandSubscription = _repository
        .watchCommand(snapshot.deviceId, id)
        .listen((result) {
          commandResult = result;
          if (!_disposed) notifyListeners();
        });
    unawaited(_repository.submitCommand(snapshot.deviceId, command));
  }

  void retryPreparation() {
    controlCommand = null;
    final id =
        'simulation-command-$archiveRunId-${DateTime.now().toUtc().microsecondsSinceEpoch}-${++_commandSequence}';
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
    _disposed = true;
    notifications.removeListener(_notificationsChanged);
    notifications.dispose();
    _timer?.cancel();
    _subscription.cancel();
    _commandSubscription?.cancel();
    _repository.dispose();
    super.dispose();
  }
}
