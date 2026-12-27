import 'dart:async';

import '../../domain/machine_models.dart';
import '../../domain/machine_repository.dart';
import 'simulation_engine.dart';
import 'simulation_scenario.dart';

class RetryPreparationCommand implements MachineCommand {
  const RetryPreparationCommand(this.id, this.requestedAt);

  @override
  final String id;
  @override
  final DateTime requestedAt;
  @override
  String get capabilityCode => 'retry_preparation';
}

class SimulationRepository implements MachineRepository, CommandRepository {
  SimulationRepository({
    this.deviceId = SimulationEngine.deviceId,
    this.parameters = const SimulationParameters(),
    this.capabilities = const DeviceCapabilities(),
    this.failManualConfirmation = false,
    Map<String, dynamic>? checkpoint,
  }) {
    if (checkpoint != null) {
      try {
        _engine = _newEngine(
          SimulationScenario.values.byName(checkpoint['scenario'] as String),
        );
        _engine.restoreCheckpoint(checkpoint);
        // A restart cannot confirm a command whose result was not recorded.
        for (final row
            in (checkpoint['pendingControls'] as List? ?? const [])) {
          final data = row as Map<String, dynamic>;
          final id = data['id'] as String;
          final at = DateTime.parse(data['at'] as String);
          final command = data['mode'] != null
              ? ControlCommand.mode(
                  id,
                  at,
                  OperatingMode.values.byName(data['mode'] as String),
                )
              : ControlCommand.actuator(
                  id,
                  at,
                  ActuatorKind.values.byName(data['actuator'] as String),
                  ActuatorPosition.values.byName(data['position'] as String),
                );
          _commands[id] = command;
          _commandBatches[id] = data['batch'] as String?;
          if (data['applied'] == true) _applied[id] = _engine.step;
          _record(id, CommandStatus.failed, 'control_unconfirmed');
          _commands.remove(id);
          _applied.remove(id);
        }
        restored = true;
        return;
      } on Object {
        // The local checkpoint is optional and may be corrupted.
      }
    }
    reset();
  }

  final String deviceId;
  final SimulationParameters parameters;
  final DeviceCapabilities capabilities;
  final bool failManualConfirmation;
  final _snapshots = StreamController<MachineSnapshot>.broadcast(sync: true);
  final _results = StreamController<CommandResult>.broadcast(sync: true);
  final _commands = <String, MachineCommand>{};
  final _latest = <String, CommandResult>{};
  final _applied = <String, int>{};
  final _commandBatches = <String, String?>{};
  late SimulationEngine _engine;
  bool restored = false;
  Map<String, dynamic> checkpoint() => {
    ..._engine.checkpoint(),
    'pendingControls': [
      for (final command in _commands.values.whereType<ControlCommand>())
        {
          'id': command.id,
          'at': command.requestedAt.toIso8601String(),
          'mode': command.mode?.name,
          'actuator': command.actuator?.name,
          'position': command.position?.name,
          'batch': _commandBatches[command.id],
          'applied': _applied.containsKey(command.id),
        },
    ],
  };

  MachineSnapshot get snapshot => _engine.snapshot;
  SimulationScenario get scenario => _engine.scenario;

  void failPending() {
    if (_commands.isEmpty) return;
    for (final command in _commands.values.toList()) {
      _record(command.id, CommandStatus.failed, 'simulation_reset');
    }
    _commands.clear();
    _applied.clear();
    _commandBatches.clear();
    _snapshots.add(snapshot);
  }

  void reset([SimulationScenario scenario = SimulationScenario.normal]) {
    failPending();
    _engine = _newEngine(scenario);
    _snapshots.add(snapshot);
  }

  SimulationEngine _newEngine(SimulationScenario scenario) => SimulationEngine(
    simulatedDeviceId: deviceId,
    scenario: scenario,
    parameters: parameters,
    failManualConfirmation: failManualConfirmation,
    capabilities: switch (scenario) {
      SimulationScenario.lowOxygen || SimulationScenario.oxygenUnavailable =>
        const DeviceCapabilities(oxygenInstalled: true),
      _ => capabilities,
    },
  );

  void advance() {
    _engine.advance();
    for (final command in _commands.values.toList()) {
      if (snapshot.telemetry != TelemetryStatus.live) {
        _record(command.id, CommandStatus.timedOut, 'telemetry_unavailable');
        _commands.remove(command.id);
        _applied.remove(command.id);
      } else if (_latest[command.id]!.status == CommandStatus.requested) {
        _record(command.id, CommandStatus.acknowledged);
      } else if (command is ControlCommand) {
        final blocked =
            command.mode != OperatingMode.automatic &&
                _commandBatches[command.id] !=
                    snapshot.subsystems[Subsystem.reactor]?.batchId
            ? 'control_batch_changed'
            : _engine.controlBlock(command);
        if (blocked != null) {
          _record(command.id, CommandStatus.rejected, blocked);
          _commands.remove(command.id);
          _applied.remove(command.id);
        } else if (!_applied.containsKey(command.id)) {
          _engine.applyControl(command);
          _applied[command.id] = _engine.step;
        } else {
          final state = snapshot.actuators
              .where((a) => a.kind == command.actuator)
              .firstOrNull;
          final confirmed = command.mode != null
              ? snapshot.operatingMode == command.mode &&
                    snapshot.actuators.every(
                      (a) =>
                          a.confirmed != null &&
                          a.commanded == a.confirmed &&
                          (command.mode != OperatingMode.manual ||
                              a.kind == ActuatorKind.ventilationFan ||
                              a.confirmed == ActuatorPosition.off),
                    )
              : state?.confirmed == command.position &&
                    state?.commanded == command.position &&
                    state?.confirmedAt != null;
          if (confirmed || _engine.step - _applied[command.id]! >= 8) {
            _record(
              command.id,
              confirmed ? CommandStatus.executed : CommandStatus.failed,
              confirmed ? null : 'control_unconfirmed',
            );
            _commands.remove(command.id);
            _applied.remove(command.id);
          }
        }
      } else {
        final executed = _engine.retryPreparation();
        _record(
          command.id,
          executed ? CommandStatus.executed : CommandStatus.rejected,
          executed ? null : 'no_recoverable_fault',
        );
        _commands.remove(command.id);
      }
    }
    _snapshots.add(snapshot);
  }

  void _checkDevice(String deviceId) {
    if (deviceId != this.deviceId) {
      throw ArgumentError.value(
        deviceId,
        'deviceId',
        'Unknown simulated device',
      );
    }
  }

  @override
  Stream<MachineSnapshot> watchSnapshots(String deviceId) {
    _checkDevice(deviceId);
    return Stream.multi((subscriber) {
      final subscription = _snapshots.stream.listen(
        subscriber.addSync,
        onDone: subscriber.closeSync,
      );
      subscriber.onCancel = subscription.cancel;
      subscriber.addSync(snapshot);
    });
  }

  @override
  Stream<List<MachineAlert>> watchAlerts(String deviceId) =>
      watchSnapshots(deviceId).map((snapshot) => snapshot.alerts);

  @override
  Future<List<BatchRecord>> loadBatches(String deviceId) async {
    _checkDevice(deviceId);
    return snapshot.batches;
  }

  @override
  Future<List<ProcessEvent>> loadBatchEvents(
    String deviceId,
    String batchId,
  ) async {
    _checkDevice(deviceId);
    return snapshot.events.where((event) => event.batchId == batchId).toList();
  }

  @override
  Future<List<SensorSample>> loadSensorHistory({
    required String deviceId,
    required String sensorId,
    required DateTime from,
    required DateTime to,
  }) async {
    _checkDevice(deviceId);
    return _engine.history
        .where(
          (sample) =>
              sample.sensorId == sensorId &&
              !sample.observedAt.isBefore(from) &&
              sample.observedAt.isBefore(to),
        )
        .toList();
  }

  CommandResult _record(String id, CommandStatus status, [String? reason]) {
    final result = CommandResult(
      commandId: id,
      status: status,
      updatedAt: _engine.now,
      reasonCode: reason,
    );
    final command = _commands[id];
    if (command is ControlCommand) {
      _engine.recordControl(
        command,
        status,
        reason,
        batchId: _commandBatches[id],
        cancelIntent: _applied.containsKey(id),
      );
    }
    _latest[id] = result;
    if (_latest.length > 256) {
      final old = _latest.keys.firstWhere(
        (key) => !_commands.containsKey(key) && key != id,
        orElse: () => id,
      );
      if (old != id) {
        _latest.remove(old);
        _commandBatches.remove(old);
      }
    }
    _results.add(result);
    return result;
  }

  @override
  Future<CommandResult> submitCommand(
    String deviceId,
    MachineCommand command,
  ) async {
    _checkDevice(deviceId);
    final existing = _latest[command.id];
    if (existing != null) return existing;
    if (command is ControlCommand) {
      _commands[command.id] = command;
      _commandBatches[command.id] =
          snapshot.subsystems[Subsystem.reactor]?.batchId;
      final blocked = _commands.length > 1
          ? 'control_pending'
          : _engine.controlBlock(command);
      if (blocked != null) {
        final result = _record(command.id, CommandStatus.rejected, blocked);
        _commands.remove(command.id);
        _snapshots.add(snapshot);
        return result;
      }
    } else if (command is! RetryPreparationCommand) {
      return _record(command.id, CommandStatus.rejected, 'unsupported_command');
    }
    _commands[command.id] = command;
    final result = _record(command.id, CommandStatus.requested);
    _snapshots.add(snapshot);
    return result;
  }

  @override
  Stream<CommandResult> watchCommand(String deviceId, String commandId) {
    _checkDevice(deviceId);
    return Stream.multi((subscriber) {
      final subscription = _results.stream
          .where((result) => result.commandId == commandId)
          .listen(subscriber.addSync, onDone: subscriber.closeSync);
      subscriber.onCancel = subscription.cancel;
      final latest = _latest[commandId];
      if (latest != null) subscriber.addSync(latest);
    });
  }

  void dispose() {
    _snapshots.close();
    _results.close();
  }
}
