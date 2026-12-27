import 'machine_models.dart';

abstract interface class MachineRepository {
  /// Emits the latest available snapshot on subscription and subsequent updates.
  Stream<MachineSnapshot> watchSnapshots(String deviceId);

  Stream<List<MachineAlert>> watchAlerts(String deviceId);

  Future<List<BatchRecord>> loadBatches(String deviceId);

  Future<List<ProcessEvent>> loadBatchEvents(String deviceId, String batchId);

  /// Returns samples in observation order in the half-open interval [from, to).
  Future<List<SensorSample>> loadSensorHistory({
    required String deviceId,
    required String sensorId,
    required DateTime from,
    required DateTime to,
  });
}

/// A capability-specific request type can supply additional typed arguments
/// once the supported commands have been confirmed.
abstract interface class MachineCommand {
  String get id;
  String get capabilityCode;
  DateTime get requestedAt;
}

abstract interface class CommandRepository {
  /// Returns the initial lifecycle result for the request's correlation ID.
  Future<CommandResult> submitCommand(String deviceId, MachineCommand command);

  /// Emits the latest lifecycle result and subsequent updates.
  Stream<CommandResult> watchCommand(String deviceId, String commandId);
}

/// Intent only. Execution requires authoritative adapter evidence.
class ControlCommand implements MachineCommand {
  const ControlCommand.mode(this.id, this.requestedAt, this.mode)
    : actuator = null,
      position = null;
  const ControlCommand.actuator(
    this.id,
    this.requestedAt,
    this.actuator,
    this.position,
  ) : mode = null;
  @override
  final String id;
  @override
  final DateTime requestedAt;
  final OperatingMode? mode;
  final ActuatorKind? actuator;
  final ActuatorPosition? position;
  @override
  String get capabilityCode => 'reactor_control';
}
