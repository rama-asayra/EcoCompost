enum DataSource { simulated, hardware }

enum TelemetryStatus { live, stale, disconnected }

enum WasteClassification { organic, nonOrganic }

enum ConveyorDirection { stopped, forward, reverse }

class DeviceCapabilities {
  const DeviceCapabilities({this.oxygenInstalled = false});

  final bool oxygenInstalled;
}

enum CriterionStatus { met, unmet, notMeasured }

enum ReadinessCriterion {
  processingComplete,
  verificationEvidence,
  sensorsAvailable,
  temperature,
  moisture,
  oxygen,
  ammonia,
  actuatorsStopped,
}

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

enum SensorUnit { celsius, percent, partsPerMillion, grams, ph, raw }

enum SampleQuality { measured, simulated, unavailable }

enum ActuatorKind { mixer, heater, waterPump, ventilationFan }

enum ActuatorPosition { on, off, open, closed }

enum ControlReason {
  periodicMixing,
  periodicAeration,
  lowTemperature,
  lowMoisture,
  highTemperature,
  highAmmonia,
  lowOxygen,
}

class ControlDemand {
  const ControlDemand(this.reason, {this.reading, this.threshold});

  final ControlReason reason;
  final SensorSample? reading;
  final double? threshold;
}

enum OperatingMode { automatic, manual }

enum ProcessEventKind { transition, automaticAction, discharge, fault, command }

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
    this.sawdustTargetGrams,
    this.sawdustGrams,
    this.outputGrams,
  });

  final String id;
  final BatchStage stage;
  final DateTime createdAt;
  final DateTime updatedAt;
  final MaturityStatus maturity;
  final double? organicGrams;
  final double? sawdustTargetGrams;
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
    this.demands = const [],
  });

  final ActuatorKind kind;
  final ActuatorPosition? commanded;
  final DateTime? commandedAt;
  final ActuatorPosition? confirmed;
  final DateTime? confirmedAt;
  final List<ControlDemand> demands;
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
    this.threshold,
    this.result,
    this.commandId,
    this.requestedMode,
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
  final double? threshold;
  final CommandStatus? result;
  final String? commandId;
  final OperatingMode? requestedMode;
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

/// Operating reference values supplied by the device or simulation adapter.
class ReactorReference {
  const ReactorReference(this.unit, {this.minimum, this.maximum});
  final SensorUnit unit;
  final double? minimum, maximum;
}

class ReactorReferences {
  ReactorReferences({
    required Map<SensorKind, ReactorReference> conditions,
    this.maxTemperatureDifference,
    this.stabilityWindow,
    this.sampleInterval,
    Map<SensorKind, double> maximumSpread = const {},
    this.oxygenRequired = false,
  }) : maximumSpread = Map.unmodifiable(maximumSpread),
       conditions = Map.unmodifiable(conditions);

  final Duration? stabilityWindow, sampleInterval;
  final Map<SensorKind, double> maximumSpread;
  final bool oxygenRequired;

  final Map<SensorKind, ReactorReference> conditions;
  final double? maxTemperatureDifference;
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
    this.operatingMode = OperatingMode.automatic,
    this.telemetry = TelemetryStatus.live,
    this.bufferCapacityGrams,
    this.preparationTargetGrams,
    this.reactorReferences,
    Iterable<ProcessEvent> events = const [],
    Iterable<MachineAlert> alerts = const [],
    Iterable<SensorSample> recentSamples = const [],
    this.classification,
    ConveyorDirection? conveyor,
    this.capabilities = const DeviceCapabilities(),
    Map<ReadinessCriterion, CriterionStatus> readiness = const {},
  }) : reportedConveyor = conveyor,
       subsystems = Map.unmodifiable(subsystems),
       batches = List.unmodifiable(batches),
       samples = List.unmodifiable(samples),
       actuators = List.unmodifiable(actuators),
       events = List.unmodifiable(events),
       alerts = List.unmodifiable(alerts),
       recentSamples = List.unmodifiable(recentSamples),
       readiness = Map.unmodifiable(readiness);

  final String deviceId;
  final DataSource source;
  final DateTime observedAt;
  final Map<Subsystem, SubsystemState> subsystems;
  final List<BatchRecord> batches;
  final List<SensorSample> samples;
  final List<ActuatorState> actuators;
  final OperatingMode operatingMode;
  final TelemetryStatus telemetry;
  final double? bufferCapacityGrams, preparationTargetGrams;
  final ReactorReferences? reactorReferences;
  final List<ProcessEvent> events;
  final List<MachineAlert> alerts;
  final List<SensorSample> recentSamples;
  final WasteClassification? classification;
  final ConveyorDirection? reportedConveyor;
  ConveyorDirection get conveyor =>
      reportedConveyor ?? ConveyorDirection.stopped;
  final DeviceCapabilities capabilities;
  final Map<ReadinessCriterion, CriterionStatus> readiness;
}
