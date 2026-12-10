enum DataSource { simulated, hardware }

enum Subsystem {
  intake,
  cuttingPress,
  buffer,
  dosing,
  transfer,
  reactor,
  output,
}

enum OperatingState {
  idle,
  waiting,
  active,
  completed,
  blocked,
  fault,
  unavailable,
}

enum BatchStage {
  collecting,
  preparing,
  transferring,
  processing,
  processed,
  discharged,
}

enum MaturityStatus { unverified, verified }

enum SensorKind { temperature, moisture, oxygen, ammonia, weight, ph }

enum SensorUnit { celsius, percent, partsPerMillion, grams, ph }

enum SampleQuality { measured, simulated, unavailable }

enum ActuatorKind { mixer, heater, waterPump, aeration, ventilation }

enum ActuatorPosition { on, off, open, closed }

enum ProcessEventKind { transition, automaticAction, discharge, fault }

enum AlertSeverity { information, warning, critical }

enum CommandStatus {
  requested,
  acknowledged,
  executed,
  rejected,
  failed,
  timedOut,
}

class SubsystemState {
  const SubsystemState({
    required this.subsystem,
    required this.state,
    required this.updatedAt,
    this.batchId,
    this.reasonCode,
  });

  final Subsystem subsystem;
  final OperatingState state;
  final DateTime updatedAt;
  final String? batchId;
  final String? reasonCode;
}

class BatchRecord {
  const BatchRecord({
    required this.id,
    required this.stage,
    required this.createdAt,
    required this.updatedAt,
    this.maturity = MaturityStatus.unverified,
    this.organicGrams,
    this.sawdustGrams,
    this.outputGrams,
  });

  final String id;
  final BatchStage stage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final MaturityStatus maturity;
  final double? organicGrams;
  final double? sawdustGrams;
  final double? outputGrams;
}

class SensorSample {
  const SensorSample({
    required this.sensorId,
    required this.kind,
    required this.unit,
    required this.observedAt,
    required this.quality,
    this.value,
    this.batchId,
  }) : assert((value == null) == (quality == SampleQuality.unavailable));

  final String sensorId;
  final SensorKind kind;
  final SensorUnit unit;
  final DateTime observedAt;
  final SampleQuality quality;
  final double? value;
  final String? batchId;
}

class ActuatorState {
  const ActuatorState({
    required this.kind,
    this.commanded,
    this.commandedAt,
    this.confirmed,
    this.confirmedAt,
  });

  final ActuatorKind kind;
  final ActuatorPosition? commanded;
  final DateTime? commandedAt;
  final ActuatorPosition? confirmed;
  final DateTime? confirmedAt;
}

class ProcessEvent {
  const ProcessEvent({
    required this.id,
    required this.kind,
    required this.subsystem,
    required this.startedAt,
    this.endedAt,
    this.batchId,
    this.reasonCode,
    this.trigger,
    this.actuator,
    this.outputGrams,
  });

  final String id;
  final ProcessEventKind kind;
  final Subsystem subsystem;
  final DateTime startedAt;
  final DateTime? endedAt;
  final String? batchId;
  final String? reasonCode;
  final SensorSample? trigger;
  final ActuatorState? actuator;
  final double? outputGrams;
}

class MachineAlert {
  const MachineAlert({
    required this.id,
    required this.severity,
    required this.code,
    required this.raisedAt,
    this.subsystem,
    this.batchId,
    this.resolvedAt,
  });

  final String id;
  final AlertSeverity severity;
  final String code;
  final DateTime raisedAt;
  final Subsystem? subsystem;
  final String? batchId;
  final DateTime? resolvedAt;
}

class CommandResult {
  const CommandResult({
    required this.commandId,
    required this.status,
    required this.updatedAt,
    this.reasonCode,
  });

  final String commandId;
  final CommandStatus status;
  final DateTime updatedAt;
  final String? reasonCode;
}

class MachineSnapshot {
  MachineSnapshot({
    required this.deviceId,
    required this.source,
    required this.observedAt,
    required Map<Subsystem, SubsystemState> subsystems,
    Iterable<BatchRecord> batches = const [],
    Iterable<SensorSample> samples = const [],
    Iterable<ActuatorState> actuators = const [],
  }) : subsystems = Map.unmodifiable(subsystems),
       batches = List.unmodifiable(batches),
       samples = List.unmodifiable(samples),
       actuators = List.unmodifiable(actuators);

  final String deviceId;
  final DataSource source;
  final DateTime observedAt;
  final Map<Subsystem, SubsystemState> subsystems;
  final List<BatchRecord> batches;
  final List<SensorSample> samples;
  final List<ActuatorState> actuators;
}
