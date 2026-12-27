part of 'simulation_engine.dart';

/// Serialization helpers shared by the local simulation archive.
class SimulationArchiveCodec {
  static List<Object?> batch(BatchRecord value) => _batchData(value);
  static BatchRecord readBatch(Object? value) => _batchFrom(value);
  static List<Object?> sample(SensorSample value) => _sampleData(value);
  static SensorSample readSample(Object? value) => _sampleFrom(value);
  static List<Object?> event(ProcessEvent value) => _eventData(value);
  static ProcessEvent readEvent(Object? value) => _eventFrom(value);
  static List<Object?> alert(MachineAlert value) => _alertData(value);
  static MachineAlert readAlert(Object? value) => _alertFrom(value);
}

/// Private demo checkpoint codec. UTC timestamps are epoch milliseconds.
extension SimulationCheckpoint on SimulationEngine {
  Map<String, dynamic> checkpoint() => {
    'scenario': scenario.name,
    'mode': operatingMode.name,
    'manual': _manual.map((key, value) => MapEntry(key.name, value.name)),
    'step': step,
    'nextBatch': _nextBatch,
    'nextEvent': _nextEvent,
    'nextAlert': _nextAlert,
    'buffer': _bufferId,
    'reactor': _reactorId,
    'counters': [
      _reactorAge,
      _feedCount,
      _stableCount,
      _dosingSteps,
      _transferSteps,
      _outputSteps,
    ],
    'fault': _faultInjected,
    'classification': _classification?.name,
    'control': _reactorControl.latched.map((reason) => reason.name).toList(),
    'filtered': _filtered.values.map(_sampleData).toList(),
    'batches': _batches.values.map(_batchData).toList(),
    'states': _states.values.map(_stateData).toList(),
    'actuators': _actuators.values.map(_actuatorData).toList(),
    'pending': _pendingActions.values.map(_actuatorData).toList(),
    'events': _events.map(_eventData).toList(),
    'alerts': _alerts.map(_alertData).toList(),
    'history': _history.map(_sampleData).toList(),
    'samples': snapshot.samples.map(_sampleData).toList(),
    'observed': _epoch(snapshot.observedAt),
    'telemetry': snapshot.telemetry.name,
    'conveyor': snapshot.conveyor.name,
    'readiness': snapshot.readiness.map(
      (key, value) => MapEntry(key.name, value.name),
    ),
    if (!_publishing)
      'held': {
        'batches': snapshot.batches.map(_batchData).toList(),
        'states': snapshot.subsystems.values.map(_stateData).toList(),
        'actuators': snapshot.actuators.map(_actuatorData).toList(),
        'events': snapshot.events.map(_eventData).toList(),
        'classification': snapshot.classification?.name,
      },
  };

  /// Called on a new engine. A failed decode is discarded by the caller.
  void restoreCheckpoint(Map<String, dynamic> data) {
    operatingMode = OperatingMode.values.byName(
      data['mode'] as String? ?? 'automatic',
    );
    _manual.clear();
    for (final entry
        in (data['manual'] as Map<String, dynamic>? ?? {}).entries) {
      _manual[ActuatorKind.values.byName(entry.key)] = ActuatorPosition.values
          .byName(entry.value as String);
    }
    step = data['step'] as int;
    _nextBatch = data['nextBatch'] as int;
    _nextEvent = data['nextEvent'] as int;
    _nextAlert = data['nextAlert'] as int;
    _bufferId = data['buffer'] as String;
    _reactorId = data['reactor'] as String?;
    final counters = (data['counters'] as List).cast<int>();
    if (step < 0 ||
        step > 1000000000 ||
        counters.length != 6 ||
        counters.any((value) => value < 0) ||
        _nextBatch < 3 ||
        _nextEvent < 1 ||
        _nextAlert < 1) {
      throw const FormatException('Invalid counters');
    }
    _reactorAge = counters[0];
    _feedCount = counters[1];
    _stableCount = counters[2];
    _dosingSteps = counters[3];
    _transferSteps = counters[4];
    _outputSteps = counters[5];
    _faultInjected = data['fault'] as bool;
    _classification = _optional(
      WasteClassification.values,
      data['classification'],
    );
    _reactorControl.restore(
      _list(
        data,
        'control',
        7,
        (value) => ControlReason.values.byName(value as String),
      ),
    );
    _replace(
      _filtered,
      _list(data, 'filtered', 7, _sampleFrom),
      (sample) => sample.sensorId,
    );
    _replace(
      _batches,
      _list(data, 'batches', SimulationEngine.batchLimit, _batchFrom),
      (batch) => batch.id,
    );
    _replace(
      _states,
      _list(data, 'states', 7, _stateFrom),
      (state) => state.subsystem,
    );
    _replace(
      _actuators,
      _list(data, 'actuators', 4, _actuatorFrom),
      (actuator) => actuator.kind,
    );
    _replace(
      _pendingActions,
      _list(data, 'pending', 4, _actuatorFrom),
      (actuator) => actuator.kind,
    );
    if (_states.length != Subsystem.values.length ||
        !_batches.containsKey(_bufferId) ||
        (_reactorId != null && !_batches.containsKey(_reactorId))) {
      throw const FormatException('Missing active state');
    }
    _events
      ..clear()
      ..addAll(_list(data, 'events', SimulationEngine.eventLimit, _eventFrom));
    _alerts
      ..clear()
      ..addAll(_list(data, 'alerts', SimulationEngine.alertLimit, _alertFrom));
    _history
      ..clear()
      ..addAll(
        _list(data, 'history', SimulationEngine.sampleLimit, _sampleFrom),
      );
    final held = data['held'] as Map<String, dynamic>?;
    final reportedStates = held == null
        ? _states
        : {
            for (final value in _list(held, 'states', 7, _stateFrom))
              value.subsystem: value,
          };
    final observed = _time(data['observed'])!;
    if (reportedStates.length != Subsystem.values.length ||
        observed.isAfter(now) ||
        observed.isBefore(_start)) {
      throw const FormatException('Invalid reported state');
    }
    snapshot = MachineSnapshot(
      deviceId: simulatedDeviceId,
      operatingMode: operatingMode,
      source: DataSource.simulated,
      observedAt: observed,
      telemetry: TelemetryStatus.values.byName(data['telemetry'] as String),
      subsystems: reportedStates,
      batches: held == null
          ? _batches.values
          : _list(held, 'batches', SimulationEngine.batchLimit, _batchFrom),
      samples: _list(data, 'samples', 7, _sampleFrom),
      actuators: held == null
          ? _actuators.values
          : _list(held, 'actuators', 4, _actuatorFrom),
      events: held == null
          ? _events
          : _list(held, 'events', SimulationEngine.eventLimit, _eventFrom),
      alerts: _alerts,
      recentSamples: _history,
      capabilities: capabilities,
      bufferCapacityGrams: parameters.capacityGrams,
      preparationTargetGrams: _preparationTarget,
      reactorReferences: _reactorReferences,
      classification: held == null
          ? _classification
          : _optional(WasteClassification.values, held['classification']),
      conveyor: ConveyorDirection.values.byName(data['conveyor'] as String),
      readiness: (data['readiness'] as Map<String, dynamic>).map(
        (key, value) => MapEntry(
          ReadinessCriterion.values.byName(key),
          CriterionStatus.values.byName(value as String),
        ),
      ),
    );
  }
}

List<T> _list<T>(
  Map<String, dynamic> data,
  String key,
  int limit,
  T Function(Object?) read,
) {
  final entries = data[key] as List;
  if (entries.length > limit) throw const FormatException('Too many entries');
  return entries.map(read).toList();
}

void _replace<K, T>(Map<K, T> map, Iterable<T> values, K Function(T) keyOf) {
  map.clear();
  for (final value in values) {
    map[keyOf(value)] = value;
  }
}

int? _epoch(DateTime? date) => date?.millisecondsSinceEpoch;
DateTime? _time(Object? value) => value == null
    ? null
    : DateTime.fromMillisecondsSinceEpoch(value as int, isUtc: true);
T? _optional<T extends Enum>(List<T> values, Object? name) =>
    name == null ? null : values.byName(name as String);
double? _number(Object? value) => (value as num?)?.toDouble();

List<Object?> _stateData(SubsystemState s) => [
  s.subsystem.name,
  s.state.name,
  _epoch(s.updatedAt),
  s.batchId,
  s.reasonCode,
];
SubsystemState _stateFrom(Object? data) {
  final row = data as List;
  return SubsystemState(
    subsystem: Subsystem.values.byName(row[0] as String),
    state: OperatingState.values.byName(row[1] as String),
    updatedAt: _time(row[2])!,
    batchId: row[3] as String?,
    reasonCode: row[4] as String,
  );
}

List<Object?> _batchData(BatchRecord b) => [
  b.id,
  b.stage.name,
  _epoch(b.createdAt),
  _epoch(b.updatedAt),
  b.maturity.name,
  b.organicGrams,
  b.sawdustTargetGrams,
  b.sawdustGrams,
  b.outputGrams,
];
BatchRecord _batchFrom(Object? data) {
  final row = data as List;
  return BatchRecord(
    id: row[0] as String,
    stage: BatchStage.values.byName(row[1] as String),
    createdAt: _time(row[2])!,
    updatedAt: _time(row[3])!,
    maturity: MaturityStatus.values.byName(row[4] as String),
    organicGrams: _number(row[5]),
    sawdustTargetGrams: _number(row[6]),
    sawdustGrams: _number(row[7]),
    outputGrams: _number(row[8]),
  );
}

List<Object?> _sampleData(SensorSample s) => [
  s.sensorId,
  s.kind.name,
  s.unit.name,
  _epoch(s.observedAt),
  s.quality.name,
  s.value,
  s.batchId,
];
SensorSample _sampleFrom(Object? data) {
  final row = data as List;
  final quality = SampleQuality.values.byName(row[4] as String);
  final value = _number(row[5]);
  if ((quality == SampleQuality.unavailable) != (value == null)) {
    throw const FormatException('Invalid sample quality');
  }
  return SensorSample(
    sensorId: row[0] as String,
    kind: SensorKind.values.byName(row[1] as String),
    unit: SensorUnit.values.byName(row[2] as String),
    observedAt: _time(row[3])!,
    quality: quality,
    value: value,
    batchId: row[6] as String?,
  );
}

List<Object?> _actuatorData(ActuatorState a) => [
  a.kind.name,
  a.commanded?.name,
  _epoch(a.commandedAt),
  a.confirmed?.name,
  _epoch(a.confirmedAt),
  for (final d in a.demands)
    [
      d.reason.name,
      d.reading == null ? null : _sampleData(d.reading!),
      d.threshold,
    ],
];
ActuatorState _actuatorFrom(Object? data) {
  final row = data as List;
  return ActuatorState(
    kind: ActuatorKind.values.byName(row[0] as String),
    commanded: _optional(ActuatorPosition.values, row[1]),
    commandedAt: _time(row[2]),
    confirmed: _optional(ActuatorPosition.values, row[3]),
    confirmedAt: _time(row[4]),
    demands: [
      for (final d in row.skip(5).cast<List>())
        ControlDemand(
          ControlReason.values.byName(d[0] as String),
          reading: d[1] == null ? null : _sampleFrom(d[1]),
          threshold: _number(d[2]),
        ),
    ],
  );
}

List<Object?> _eventData(ProcessEvent e) => [
  e.id,
  e.kind.name,
  e.subsystem.name,
  _epoch(e.startedAt),
  _epoch(e.endedAt),
  e.batchId,
  e.reasonCode,
  e.trigger == null ? null : _sampleData(e.trigger!),
  e.actuator == null ? null : _actuatorData(e.actuator!),
  e.outputGrams,
  e.threshold,
  e.result?.name,
  e.commandId,
  e.requestedMode?.name,
];
ProcessEvent _eventFrom(Object? data) {
  final row = data as List;
  return ProcessEvent(
    id: row[0] as String,
    kind: ProcessEventKind.values.byName(row[1] as String),
    subsystem: Subsystem.values.byName(row[2] as String),
    startedAt: _time(row[3])!,
    endedAt: _time(row[4]),
    batchId: row[5] as String?,
    reasonCode: row[6] as String?,
    trigger: row[7] == null ? null : _sampleFrom(row[7]),
    actuator: row[8] == null ? null : _actuatorFrom(row[8]),
    outputGrams: _number(row[9]),
    threshold: _number(row[10]),
    result: _optional(CommandStatus.values, row[11]),
    commandId: row.length > 12 ? row[12] as String? : null,
    requestedMode: row.length > 13
        ? _optional(OperatingMode.values, row[13])
        : null,
  );
}

List<Object?> _alertData(MachineAlert a) => [
  a.id,
  a.severity.name,
  a.code,
  _epoch(a.raisedAt),
  a.subsystem?.name,
  a.batchId,
  _epoch(a.resolvedAt),
];
MachineAlert _alertFrom(Object? data) {
  final row = data as List;
  return MachineAlert(
    id: row[0] as String,
    severity: AlertSeverity.values.byName(row[1] as String),
    code: row[2] as String,
    raisedAt: _time(row[3])!,
    subsystem: _optional(Subsystem.values, row[4]),
    batchId: row[5] as String?,
    resolvedAt: _time(row[6]),
  );
}
