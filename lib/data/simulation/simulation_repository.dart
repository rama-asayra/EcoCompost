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
    Map<String, dynamic>? checkpoint,
  }) {
    if (checkpoint != null) {
      try {
        _engine = _newEngine(
          SimulationScenario.values.byName(checkpoint['scenario'] as String),
        );
        _engine.restoreCheckpoint(checkpoint);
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
  final _snapshots = StreamController<MachineSnapshot>.broadcast(sync: true);
  final _results = StreamController<CommandResult>.broadcast(sync: true);
  final _commands = <String, MachineCommand>{};
  final _latest = <String, CommandResult>{};
  late SimulationEngine _engine;
  bool restored = false;
  Map<String, dynamic> checkpoint() => _engine.checkpoint();

  MachineSnapshot get snapshot => _engine.snapshot;
  SimulationScenario get scenario => _engine.scenario;

  void reset([SimulationScenario scenario = SimulationScenario.normal]) {
    for (final command in _commands.values.toList()) {
      _record(command.id, CommandStatus.failed, 'simulation_reset');
    }
    _commands.clear();
    _engine = _newEngine(scenario);
    _snapshots.add(snapshot);
  }

  SimulationEngine _newEngine(SimulationScenario scenario) => SimulationEngine(
    simulatedDeviceId: deviceId,
    scenario: scenario,
    parameters: parameters,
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
      } else if (_latest[command.id]!.status == CommandStatus.requested) {
        _record(command.id, CommandStatus.acknowledged);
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
    _latest[id] = result;
    if (_latest.length > 256) {
      final old = _latest.keys.firstWhere(
        (key) => !_commands.containsKey(key) && key != id,
        orElse: () => id,
      );
      if (old != id) _latest.remove(old);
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
    if (command is! RetryPreparationCommand) {
      return _record(command.id, CommandStatus.rejected, 'unsupported_command');
    }
    _commands[command.id] = command;
    return _record(command.id, CommandStatus.requested);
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
