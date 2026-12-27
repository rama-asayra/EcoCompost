import '../../domain/machine_models.dart';
import '../../domain/machine_repository.dart';
import 'simulation_scenario.dart';
import 'reactor_control.dart';

part 'simulation_checkpoint.dart';

class SimulationEngine {
  static const sampleLimit = 630;
  static const eventLimit = 512;
  static const alertLimit = 80;
  static const batchLimit = 40;
  SimulationEngine({
    this.simulatedDeviceId = deviceId,
    this.scenario = SimulationScenario.normal,
    this.parameters = const SimulationParameters(),
    this.capabilities = const DeviceCapabilities(),
    this.failManualConfirmation = false,
  }) : _reactorControl = ReactorControl(parameters) {
    _batches['002'] = BatchRecord(
      id: '002',
      stage: BatchStage.collecting,
      createdAt: now,
      updatedAt: now,
      organicGrams: switch (scenario) {
        SimulationScenario.dosing ||
        SimulationScenario.blockedTransfer => parameters.preparationGrams,
        SimulationScenario.occupiedBuffer => parameters.portionGrams,
        _ => 0,
      },
    );
    for (final subsystem in Subsystem.values) {
      _set(subsystem, OperatingState.idle, 'idle');
    }
    if (scenario != SimulationScenario.transfer &&
        scenario != SimulationScenario.transferFailure) {
      _reactorId = '001';
      _batches['001'] = BatchRecord(
        id: '001',
        stage: BatchStage.processing,
        createdAt: now,
        updatedAt: now,
        organicGrams: 700,
        sawdustTargetGrams: 700 * parameters.sawdustRatio,
        sawdustGrams: 700 * parameters.sawdustRatio,
      );
      _set(Subsystem.reactor, OperatingState.active, 'processing', _reactorId);
      _set(Subsystem.output, OperatingState.blocked, 'processing', _reactorId);
    }
    _set(Subsystem.buffer, OperatingState.active, 'collecting', _bufferId);
    _publish();
  }

  static const deviceId = 'simulation';

  late final _reactorReferences = ReactorReferences(
    oxygenRequired: parameters.requireOxygenForDischarge,
    sampleInterval: const Duration(seconds: 1),
    stabilityWindow: Duration(seconds: parameters.stabilitySteps),
    maximumSpread: {
      SensorKind.temperature: parameters.temperatureSpread,
      SensorKind.weight: parameters.weightSpread,
      SensorKind.ammonia: parameters.ammoniaSpread,
    },
    conditions: {
      SensorKind.temperature: ReactorReference(
        SensorUnit.celsius,
        minimum: parameters.heatingBelow,
        maximum: parameters.coolingAbove,
      ),
      SensorKind.moisture: ReactorReference(
        SensorUnit.percent,
        minimum: parameters.wateringBelow,
        maximum: parameters.monitoringMoistureMaximum,
      ),
      SensorKind.ammonia: ReactorReference(
        SensorUnit.partsPerMillion,
        maximum: parameters.ammoniaFanAbove,
      ),
      if (capabilities.oxygenInstalled)
        SensorKind.oxygen: ReactorReference(
          SensorUnit.percent,
          minimum: parameters.oxygenFanBelow,
        ),
    },
    maxTemperatureDifference: parameters.monitoringTemperatureDifferenceMaximum,
  );
  final String simulatedDeviceId;
  final SimulationScenario scenario;
  final SimulationParameters parameters;
  final DeviceCapabilities capabilities;
  final bool failManualConfirmation;
  final ReactorControl _reactorControl;
  final _filtered = <String, SensorSample>{};
  final _start = DateTime.utc(2026, 1, 1, 8);
  final _batches = <String, BatchRecord>{};
  final _states = <Subsystem, SubsystemState>{};
  final _actuators = <ActuatorKind, ActuatorState>{};
  final _events = <ProcessEvent>[];
  final _alerts = <MachineAlert>[];
  final _history = <SensorSample>[];
  final _pendingActions = <ActuatorKind, ActuatorState>{};
  List<ProcessEvent> get events => List.unmodifiable(_events);
  List<SensorSample> get history => List.unmodifiable(_history);
  late MachineSnapshot snapshot;
  OperatingMode operatingMode = OperatingMode.automatic;
  final _manual = <ActuatorKind, ActuatorPosition>{};

  // Provisional demo guards. Arduino independently owns physical safety.
  String? controlBlock(ControlCommand command, {List<SensorSample>? readings}) {
    final evidence = readings ?? snapshot.samples;
    final observedAt = readings == null ? snapshot.observedAt : now;
    if (snapshot.telemetry != TelemetryStatus.live || !_publishing) {
      return 'telemetry_unavailable';
    }
    if (command.mode == OperatingMode.automatic) return null;
    if (_reactorId == null) return 'control_no_reactor';
    if (_batches[_reactorId]?.stage != BatchStage.processing) {
      return _batches[_reactorId]?.stage == BatchStage.processed
          ? 'control_processing_complete'
          : 'control_processing_required';
    }
    if (_states[Subsystem.transfer]?.state == OperatingState.active) {
      return 'control_transfer_active';
    }
    if (_states[Subsystem.output]?.state == OperatingState.active) {
      return 'control_output_active';
    }
    final fault = _states.values
        .where((s) => s.state == OperatingState.fault)
        .firstOrNull;
    if (fault != null) return 'control_fault_${fault.subsystem.name}';
    if (command.mode == OperatingMode.manual) return null;
    if (operatingMode != OperatingMode.manual) return 'manual_required';
    final kind = command.actuator;
    if (kind == null ||
        ![
          ActuatorPosition.on,
          ActuatorPosition.off,
        ].contains(command.position)) {
      return 'unsupported_command';
    }
    final demands = _reactorControl.evaluate(
      evidence,
      age: _reactorAge,
      processing: true,
    );
    final safetyDemand = demands[ActuatorKind.ventilationFan]!
        .where((d) => d.reading != null)
        .firstOrNull;
    if (kind == ActuatorKind.ventilationFan &&
        command.position == ActuatorPosition.off &&
        safetyDemand != null) {
      return 'control_fan_${safetyDemand.reason.name}';
    }
    if (command.position == ActuatorPosition.off) return null;
    final requiredIds = [
      'temperature-1',
      'temperature-2',
      'moisture',
      'ammonia',
      if (capabilities.oxygenInstalled) 'oxygen',
    ];
    for (final id in requiredIds) {
      if (!evidence.any(
        (s) =>
            s.sensorId == id &&
            s.batchId == _reactorId &&
            s.value != null &&
            s.observedAt == observedAt,
      )) {
        return 'control_sensor_$id';
      }
    }
    if (kind == ActuatorKind.heater) {
      if (evidence
          .where((s) => s.kind == SensorKind.temperature)
          .any((s) => s.value! >= parameters.coolingAbove)) {
        return 'control_temperature_limit';
      }
      if (safetyDemand != null) {
        return 'control_heater_${safetyDemand.reason.name}';
      }
      if (_manual[ActuatorKind.waterPump] == ActuatorPosition.on ||
          _actuators[ActuatorKind.waterPump]?.confirmed ==
              ActuatorPosition.on ||
          _pendingActions[ActuatorKind.waterPump]?.commanded ==
              ActuatorPosition.on) {
        return 'control_sprayer_running';
      }
    }
    if (kind == ActuatorKind.waterPump) {
      if (evidence.firstWhere((s) => s.sensorId == 'moisture').value! >=
          (parameters.monitoringMoistureMaximum ?? parameters.wateringBelow)) {
        return 'control_moisture_limit';
      }
      if (_manual[ActuatorKind.heater] == ActuatorPosition.on ||
          _actuators[ActuatorKind.heater]?.confirmed == ActuatorPosition.on ||
          _pendingActions[ActuatorKind.heater]?.commanded ==
              ActuatorPosition.on) {
        return 'control_heater_running';
      }
    }
    return null;
  }

  void applyControl(ControlCommand command) {
    if (command.mode case final mode?) {
      operatingMode = mode;
      _manual.clear();
    } else {
      _manual[command.actuator!] = command.position!;
    }
    _publish(recordSamples: false);
  }

  void recordControl(
    ControlCommand command,
    CommandStatus status,
    String? reason, {
    String? batchId,
    bool cancelIntent = false,
  }) {
    if (cancelIntent &&
        (status == CommandStatus.failed ||
            status == CommandStatus.timedOut ||
            status == CommandStatus.rejected)) {
      _manual.remove(command.actuator);
    }
    _events.add(
      ProcessEvent(
        id: 'event-${_nextEvent++}',
        kind: ProcessEventKind.command,
        commandId: command.id,
        requestedMode: command.mode,
        subsystem: Subsystem.reactor,
        batchId: batchId,
        startedAt: command.requestedAt,
        endedAt: now,
        reasonCode:
            reason ??
            (status == CommandStatus.executed && command.mode != null
                ? 'control_${command.mode!.name}'
                : 'manual_${status.name}'),
        result: status,
        actuator: command.actuator == null
            ? null
            : ActuatorState(
                kind: command.actuator!,
                commanded: command.position,
                commandedAt: command.requestedAt,
                confirmed: _actuators[command.actuator]?.confirmed,
                confirmedAt: _actuators[command.actuator]?.confirmedAt,
              ),
      ),
    );
    _publish(recordSamples: false);
  }

  int step = 0;
  int _nextBatch = 3;
  int _nextEvent = 1;
  int _nextAlert = 1;
  String _bufferId = '002';
  String? _reactorId;
  int _reactorAge = 0;
  int _feedCount = 0;
  int _stableCount = 0;
  int _dosingSteps = 0;
  int _transferSteps = 0;
  int _outputSteps = 0;
  bool _faultInjected = false;
  WasteClassification? _classification;

  DateTime get now => _start.add(Duration(seconds: step));
  bool get _disconnected =>
      scenario == SimulationScenario.disconnected && step >= 3;
  bool get _publishing =>
      !_disconnected &&
      !(scenario == SimulationScenario.staleTelemetry && step >= 3);

  BatchRecord get _buffer => _batches[_bufferId]!;
  String _reason(Subsystem subsystem) => _states[subsystem]!.reasonCode!;
  bool get _preparing => _buffer.stage != BatchStage.collecting;
  double get _preparationTarget => scenario == SimulationScenario.capacity
      ? parameters.capacityGrams
      : parameters.preparationGrams;

  bool get _preparationDue {
    final weight = _buffer.organicGrams!;
    return weight >= _preparationTarget ||
        weight + parameters.portionGrams > parameters.capacityGrams;
  }

  bool get _pressIdle => _reason(Subsystem.cuttingPress) == 'idle';
  bool get _intakeIdle =>
      const ['idle', 'intake_blocked'].contains(_reason(Subsystem.intake));

  void advance() {
    step++;
    _advanceReactor();
    _advanceOutput();
    _advanceTransfer();
    _advanceBuffer();
    _advanceDosing();
    _advancePress();
    _advanceIntake();
    _publish();
  }

  bool retryPreparation() {
    if (snapshot.telemetry != TelemetryStatus.live ||
        !(_reason(Subsystem.dosing) == 'dosing_timeout' ||
            _reason(Subsystem.transfer) == 'transfer_failed')) {
      return false;
    }
    if (_reason(Subsystem.dosing) == 'dosing_timeout') {
      _dosingSteps = 0;
      _set(Subsystem.dosing, OperatingState.active, 'dispensing', _bufferId);
    } else {
      _transferSteps = 0;
      _set(
        Subsystem.transfer,
        OperatingState.waiting,
        'awaiting_transfer',
        _bufferId,
      );
    }
    _publish(recordSamples: false);
    return true;
  }

  void _set(
    Subsystem subsystem,
    OperatingState state,
    String code, [
    String? batchId,
  ]) {
    final previous = _states[subsystem];
    if (previous?.state == state &&
        previous?.reasonCode == code &&
        previous?.batchId == batchId) {
      return;
    }
    _states[subsystem] = SubsystemState(
      subsystem: subsystem,
      state: state,
      updatedAt: now,
      reasonCode: code,
      batchId: batchId,
    );
    _events.add(
      ProcessEvent(
        id: 'event-${_nextEvent++}',
        subsystem: subsystem,
        kind: state == OperatingState.fault
            ? ProcessEventKind.fault
            : ProcessEventKind.transition,
        startedAt: now,
        batchId: batchId,
        reasonCode: code,
      ),
    );
    if (state == OperatingState.fault) {
      _alert(code, subsystem, batchId);
    } else if (previous?.state == OperatingState.fault) {
      _resolve(previous!.reasonCode!);
    }
  }

  void _alert(String code, [Subsystem? subsystem, String? batchId]) {
    if (_alerts.any(
      (alert) => alert.code == code && alert.resolvedAt == null,
    )) {
      return;
    }
    _alerts.add(
      MachineAlert(
        id: 'alert-${_nextAlert++}',
        severity: AlertSeverity.warning,
        code: code,
        raisedAt: now,
        subsystem: subsystem,
        batchId: batchId,
      ),
    );
  }

  void _resolve(String code) {
    final index = _alerts.lastIndexWhere(
      (alert) => alert.code == code && alert.resolvedAt == null,
    );
    if (index < 0) return;
    final alert = _alerts[index];
    _alerts[index] = MachineAlert(
      id: alert.id,
      severity: alert.severity,
      code: alert.code,
      raisedAt: alert.raisedAt,
      subsystem: alert.subsystem,
      batchId: alert.batchId,
      resolvedAt: now,
    );
  }

  void _updateBatch(
    BatchRecord batch,
    BatchStage stage, {
    double? organic,
    double? target,
    double? sawdust,
    double? output,
    MaturityStatus? maturity,
  }) {
    _batches[batch.id] = BatchRecord(
      id: batch.id,
      createdAt: batch.createdAt,
      updatedAt: now,
      stage: stage,
      organicGrams: organic ?? batch.organicGrams,
      sawdustTargetGrams: target ?? batch.sawdustTargetGrams,
      sawdustGrams: sawdust ?? batch.sawdustGrams,
      outputGrams: output ?? batch.outputGrams,
      maturity: maturity ?? batch.maturity,
    );
  }

  void _advanceIntake() {
    switch (_reason(Subsystem.intake)) {
      case 'capturing':
        final rejected =
            scenario == SimulationScenario.rejection && _feedCount == 1;
        _classification = rejected
            ? WasteClassification.nonOrganic
            : WasteClassification.organic;
        _set(
          Subsystem.intake,
          OperatingState.active,
          rejected ? 'rejecting' : 'conveying',
          _bufferId,
        );
      case 'conveying':
        _set(
          Subsystem.cuttingPress,
          OperatingState.waiting,
          'settling',
          _bufferId,
        );
        _set(Subsystem.intake, OperatingState.idle, 'idle');
      case 'rejecting':
        _set(Subsystem.intake, OperatingState.completed, 'rejected', _bufferId);
      case 'rejected':
        _set(Subsystem.intake, OperatingState.idle, 'idle');
      default:
        if (_preparing || _preparationDue) {
          _set(
            Subsystem.intake,
            OperatingState.blocked,
            'intake_blocked',
            _bufferId,
          );
        } else if (_pressIdle) {
          _feedCount++;
          _set(Subsystem.intake, OperatingState.active, 'capturing', _bufferId);
        } else {
          _set(Subsystem.intake, OperatingState.idle, 'idle');
        }
    }
  }

  void _advancePress() {
    switch (_reason(Subsystem.cuttingPress)) {
      case 'settling':
        _set(
          Subsystem.cuttingPress,
          OperatingState.active,
          'cutting',
          _bufferId,
        );
      case 'cutting':
        _set(
          Subsystem.cuttingPress,
          OperatingState.active,
          'pressing',
          _bufferId,
        );
      case 'pressing':
        _updateBatch(
          _buffer,
          BatchStage.collecting,
          organic: _buffer.organicGrams! + parameters.portionGrams,
        );
        _set(
          Subsystem.cuttingPress,
          OperatingState.completed,
          'delivered',
          _bufferId,
        );
      case 'delivered':
        _set(Subsystem.cuttingPress, OperatingState.idle, 'idle');
    }
  }

  void _advanceBuffer() {
    if (_preparing || !_pressIdle || !_intakeIdle || !_preparationDue) return;
    final weight = _buffer.organicGrams!;
    final canFitNext =
        weight + parameters.portionGrams <= parameters.capacityGrams;
    if (_stableCount == 0) {
      _set(
        Subsystem.buffer,
        OperatingState.waiting,
        canFitNext ? 'stabilizing' : 'capacity_reached',
        _bufferId,
      );
    }
    if (++_stableCount <= parameters.stableSteps) return;
    _updateBatch(
      _buffer,
      BatchStage.preparing,
      target: weight * parameters.sawdustRatio,
      sawdust: 0,
    );
    _set(Subsystem.buffer, OperatingState.blocked, 'weight_frozen', _bufferId);
    _set(Subsystem.dosing, OperatingState.active, 'dispensing', _bufferId);
  }

  void _advanceDosing() {
    if (_reason(Subsystem.dosing) != 'dispensing') return;
    if (scenario == SimulationScenario.dosingFailure &&
        !_faultInjected &&
        _dosingSteps >= 2) {
      _faultInjected = true;
      _set(Subsystem.dosing, OperatingState.fault, 'dosing_timeout', _bufferId);
      return;
    }
    _dosingSteps++;
    final batch = _buffer;
    final target = batch.sawdustTargetGrams!;
    final actual = (batch.sawdustGrams! + target / 4)
        .clamp(0.0, target)
        .toDouble();
    _updateBatch(batch, BatchStage.preparing, sawdust: actual);
    if (actual >= target || target - actual < .000001) {
      _set(
        Subsystem.dosing,
        OperatingState.completed,
        'dose_verified',
        _bufferId,
      );
    }
  }

  void _advanceTransfer() {
    if (_reason(Subsystem.dosing) != 'dose_verified' ||
        _reason(Subsystem.transfer) == 'transfer_failed') {
      return;
    }
    if (_reactorId != null) {
      _set(
        Subsystem.transfer,
        OperatingState.blocked,
        'reactor_occupied',
        _bufferId,
      );
      return;
    }
    if (_transferSteps == 0) {
      _updateBatch(_buffer, BatchStage.transferring);
      _set(
        Subsystem.transfer,
        OperatingState.active,
        'transferring',
        _bufferId,
      );
    }
    if (++_transferSteps < 3) return;
    if (scenario == SimulationScenario.transferFailure && !_faultInjected) {
      _faultInjected = true;
      _set(
        Subsystem.transfer,
        OperatingState.fault,
        'transfer_failed',
        _bufferId,
      );
      return;
    }
    _reactorId = _bufferId;
    _reactorAge = 0;
    _updateBatch(_buffer, BatchStage.processing);
    _set(Subsystem.reactor, OperatingState.active, 'processing', _reactorId);
    _set(Subsystem.output, OperatingState.blocked, 'processing', _reactorId);
    _set(
      Subsystem.transfer,
      OperatingState.completed,
      'transfer_confirmed',
      _reactorId,
    );
    _set(Subsystem.dosing, OperatingState.idle, 'idle');
    _bufferId = (_nextBatch++).toString().padLeft(3, '0');
    _batches[_bufferId] = BatchRecord(
      id: _bufferId,
      stage: BatchStage.collecting,
      createdAt: now,
      updatedAt: now,
      organicGrams: 0,
    );
    _stableCount = _transferSteps = _dosingSteps = 0;
    _set(Subsystem.buffer, OperatingState.active, 'collecting', _bufferId);
  }

  void _advanceReactor() {
    final id = _reactorId;
    if (id == null || _batches[id]!.stage != BatchStage.processing) return;
    if (++_reactorAge >= parameters.processingSteps) {
      _updateBatch(_batches[id]!, BatchStage.processed);
      _set(
        Subsystem.reactor,
        OperatingState.completed,
        'processing_complete',
        id,
      );
    }
  }

  void _advanceOutput() {
    final id = _reactorId;
    if (id == null) {
      if (_reason(Subsystem.output) != 'discharged') {
        _set(Subsystem.output, OperatingState.idle, 'idle');
      }
      return;
    }
    final batch = _batches[id]!;
    final samples = _reactorSamples();
    if (batch.stage != BatchStage.processed) {
      _set(Subsystem.output, OperatingState.blocked, 'processing', id);
      return;
    }
    if (scenario != SimulationScenario.verifiedDischarge) {
      _set(Subsystem.output, OperatingState.blocked, 'maturity_unverified', id);
      return;
    }
    final readiness = _readiness(samples);
    final safe = readiness.entries.every((entry) {
      if (entry.key == ReadinessCriterion.oxygen &&
          !capabilities.oxygenInstalled &&
          !parameters.requireOxygenForDischarge) {
        return entry.value == CriterionStatus.notMeasured;
      }
      return entry.value == CriterionStatus.met;
    });
    if (!safe || !_publishing) {
      _outputSteps = 0;
      _set(Subsystem.output, OperatingState.blocked, 'readiness_blocked', id);
      return;
    }
    if (batch.maturity != MaturityStatus.verified) {
      _updateBatch(
        batch,
        BatchStage.processed,
        maturity: MaturityStatus.verified,
      );
      _set(Subsystem.output, OperatingState.waiting, 'readiness_verified', id);
      return;
    }
    _set(Subsystem.output, OperatingState.active, 'discharging', id);
    if (++_outputSteps < 3) return;
    final weight = samples.last.value!;
    _updateBatch(batch, BatchStage.discharged, output: weight);
    _events.add(
      ProcessEvent(
        id: 'event-${_nextEvent++}',
        kind: ProcessEventKind.discharge,
        subsystem: Subsystem.output,
        batchId: id,
        startedAt: now,
        endedAt: now,
        outputGrams: weight,
        reasonCode: 'discharged',
      ),
    );
    _set(Subsystem.output, OperatingState.completed, 'discharged', id);
    _set(Subsystem.reactor, OperatingState.idle, 'idle');
    _reactorId = null;
    _outputSteps = 0;
  }

  Map<ReadinessCriterion, CriterionStatus> _readiness(
    List<SensorSample> samples,
  ) {
    if (samples.isEmpty) return {};
    double? value(String id) =>
        samples.where((sample) => sample.sensorId == id).firstOrNull?.value;
    CriterionStatus status(bool met) =>
        met ? CriterionStatus.met : CriterionStatus.unmet;
    CriterionStatus evaluate(double? value, bool Function(double) predicate) =>
        value == null ? CriterionStatus.notMeasured : status(predicate(value));
    final first = value('temperature-1');
    final second = value('temperature-2');
    return {
      ReadinessCriterion.processingComplete: status(
        _batches[_reactorId]?.stage == BatchStage.processed,
      ),
      ReadinessCriterion.verificationEvidence: status(
        scenario == SimulationScenario.verifiedDischarge,
      ),
      ReadinessCriterion.sensorsAvailable: status(
        samples.every((sample) => sample.value != null),
      ),
      ReadinessCriterion.temperature: first == null || second == null
          ? CriterionStatus.notMeasured
          : status(
              first < parameters.dischargeBelow &&
                  second < parameters.dischargeBelow,
            ),
      ReadinessCriterion.moisture: evaluate(
        value('moisture'),
        (value) => value >= parameters.dischargeMoistureMinimum,
      ),
      ReadinessCriterion.oxygen: evaluate(
        value('oxygen'),
        (value) => value >= parameters.dischargeOxygenMinimum,
      ),
      ReadinessCriterion.ammonia: evaluate(
        value('ammonia'),
        (value) => value <= parameters.dischargeAmmoniaMaximum,
      ),
      ReadinessCriterion.actuatorsStopped: status(
        _actuators.length == ActuatorKind.values.length &&
            first != null &&
            second != null &&
            first <= parameters.coolingAbove &&
            second <= parameters.coolingAbove &&
            (value('ammonia') ?? double.infinity) <=
                parameters.ammoniaFanAbove &&
            _actuators.values.every(
              (actuator) =>
                  actuator.demands.isEmpty &&
                  actuator.confirmed == ActuatorPosition.off &&
                  actuator.commanded == ActuatorPosition.off,
            ),
      ),
    };
  }

  List<SensorSample> _reactorSamples() {
    final batch = _batches[_reactorId];
    if (batch == null) return [];
    final age = _reactorAge;
    final processing = batch.stage == BatchStage.processing;
    final double temp = !processing
        ? 38
        : scenario == SimulationScenario.highTemperature
        ? 65 + (age % 4) * .4
        : 39 + age.clamp(0, 18) * .75;
    return [
      _sample(
        'temperature-1',
        SensorKind.temperature,
        SensorUnit.celsius,
        temp,
        batch.id,
      ),
      _sample(
        'temperature-2',
        SensorKind.temperature,
        SensorUnit.celsius,
        temp - 1.3,
        batch.id,
      ),
      _sample(
        'moisture',
        SensorKind.moisture,
        SensorUnit.percent,
        scenario == SimulationScenario.sensorUnavailable
            ? null
            : processing && scenario == SimulationScenario.lowMoisture
            ? 40 + (age % 4) * .5
            : 53 - (age % 5) * .3,
        batch.id,
      ),
      if (capabilities.oxygenInstalled)
        _sample(
          'oxygen',
          SensorKind.oxygen,
          SensorUnit.percent,
          scenario == SimulationScenario.oxygenUnavailable
              ? null
              : processing && scenario == SimulationScenario.lowOxygen
              ? 9 + (age % 4) * .2
              : processing
              ? 15 + (age % 6) * .4
              : 17,
          batch.id,
        ),
      _sample(
        'ammonia',
        SensorKind.ammonia,
        SensorUnit.partsPerMillion,
        processing && scenario == SimulationScenario.highAmmonia && age < 8
            ? 20 + (age % 4) * .5
            : 6 + (age % 5) * .3,
        batch.id,
      ),
      _sample(
        'reactor-weight',
        SensorKind.weight,
        SensorUnit.grams,
        (batch.organicGrams! + batch.sawdustGrams!) *
            (1 - age.clamp(0, 120) * .0015),
        batch.id,
      ),
    ].map(_filter).toList();
  }

  SensorSample _filter(SensorSample sample) {
    final previous = _filtered[sample.sensorId];
    final old = previous?.value;
    final current = sample.value;
    if (sample.kind == SensorKind.weight ||
        current == null ||
        old == null ||
        previous?.batchId != sample.batchId) {
      return sample;
    }
    if (previous!.observedAt == sample.observedAt) return previous;
    return _sample(
      sample.sensorId,
      sample.kind,
      sample.unit,
      old + parameters.sensorFilterAlpha * (current - old),
      sample.batchId!,
    );
  }

  SensorSample _sample(
    String id,
    SensorKind kind,
    SensorUnit unit,
    double? value,
    String batch,
  ) => SensorSample(
    sensorId: id,
    kind: kind,
    unit: unit,
    observedAt: now,
    value: value,
    quality: value == null
        ? SampleQuality.unavailable
        : SampleQuality.simulated,
    batchId: batch,
  );

  void _control(List<SensorSample> samples) {
    final id = _reactorId;
    if (id == null) {
      _actuators.clear();
      _pendingActions.clear();
      _manual.clear();
      _reactorControl.reset();
      return;
    }
    final processing = _batches[id]!.stage == BatchStage.processing;
    final demands = _reactorControl.evaluate(
      samples,
      age: _reactorAge,
      processing: processing,
    );
    for (final entry in demands.entries) {
      var effective = entry.value;
      ActuatorPosition? manualPosition;
      if (operatingMode == OperatingMode.manual) {
        manualPosition = _manual[entry.key] ?? ActuatorPosition.off;
        final probe = ControlCommand.actuator(
          'guard',
          now,
          entry.key,
          manualPosition,
        );
        if (!processing || controlBlock(probe, readings: samples) != null) {
          manualPosition = ActuatorPosition.off;
          _manual.remove(entry.key);
        }
        effective = entry.key == ActuatorKind.ventilationFan
            ? entry.value.where((d) => d.reading != null).toList()
            : [];
        if (effective.isNotEmpty) manualPosition = ActuatorPosition.on;
      }
      final failedRequiredInput = entry.key == ActuatorKind.heater
          ? samples.any(
              (sample) =>
                  sample.kind == SensorKind.temperature && sample.value == null,
            )
          : entry.key == ActuatorKind.waterPump &&
                samples.any(
                  (sample) =>
                      sample.kind == SensorKind.moisture &&
                      sample.value == null,
                );
      _actuate(
        entry.key,
        List.unmodifiable(effective),
        id,
        processing,
        bypassMinimumOn:
            failedRequiredInput ||
            (operatingMode == OperatingMode.manual &&
                manualPosition == ActuatorPosition.off),
        overridePosition: manualPosition,
      );
    }
  }

  void _actuate(
    ActuatorKind kind,
    List<ControlDemand> demands,
    String batchId,
    bool processing, {
    required bool bypassMinimumOn,
    ActuatorPosition? overridePosition,
  }) {
    final desired =
        overridePosition ??
        (demands.isEmpty ? ActuatorPosition.off : ActuatorPosition.on);
    final previous = _actuators[kind];
    var confirmed = previous?.confirmed;
    var confirmedAt = previous?.confirmedAt;
    final pending = _pendingActions.remove(kind);
    if (pending != null) {
      final executed =
          pending.commanded == desired &&
          !(operatingMode == OperatingMode.manual &&
              failManualConfirmation &&
              pending.demands.isEmpty &&
              desired == ActuatorPosition.on);
      if (executed) {
        confirmed = desired;
        confirmedAt = now;
      }
      final trigger = pending.demands.firstOrNull;
      _events.add(
        ProcessEvent(
          id: 'event-${_nextEvent++}',
          kind: operatingMode == OperatingMode.manual && pending.demands.isEmpty
              ? ProcessEventKind.command
              : ProcessEventKind.automaticAction,
          subsystem: Subsystem.reactor,
          batchId: batchId,
          startedAt: pending.commandedAt!,
          endedAt: now,
          trigger: trigger?.reading,
          threshold: trigger?.threshold,
          actuator: ActuatorState(
            kind: kind,
            commanded: pending.commanded,
            commandedAt: pending.commandedAt,
            confirmed: confirmed,
            confirmedAt: confirmedAt,
            demands: pending.demands,
          ),
          result: executed ? CommandStatus.executed : CommandStatus.rejected,
          reasonCode:
              operatingMode == OperatingMode.manual && pending.demands.isEmpty
              ? (executed ? 'manual_executed' : 'control_unconfirmed')
              : !executed
              ? 'control_request_superseded'
              : pending.demands.isNotEmpty
              ? 'control_demand'
              : processing
              ? 'no_control_demand'
              : 'processing_complete',
        ),
      );
    }
    final minimum = confirmed == ActuatorPosition.on
        ? parameters.minimumOnSteps
        : parameters.minimumOffSteps;
    final elapsed = confirmedAt == null
        ? null
        : now.difference(confirmedAt).inSeconds;
    final held =
        elapsed != null &&
        elapsed < minimum &&
        !(bypassMinimumOn && desired == ActuatorPosition.off);
    final request = confirmed != desired && !held;
    final state = ActuatorState(
      kind: kind,
      commanded: request ? desired : confirmed,
      commandedAt: request
          ? now
          : pending != null && pending.commanded != desired
          ? confirmedAt
          : previous?.commandedAt,
      confirmed: confirmed,
      confirmedAt: confirmedAt,
      demands: demands,
    );
    if (request) _pendingActions[kind] = state;
    _actuators[kind] = state;
  }

  void _boundHistory() {
    if (_history.length > sampleLimit) {
      _history.removeRange(0, _history.length - sampleLimit);
    }
    if (_events.length > eventLimit) {
      _events.removeRange(0, _events.length - eventLimit);
    }
    while (_alerts.length > alertLimit) {
      final oldestResolved = _alerts.indexWhere(
        (alert) => alert.resolvedAt != null,
      );
      if (oldestResolved < 0) break;
      _alerts.removeAt(oldestResolved);
    }
    if (_batches.length > batchLimit) {
      final oldest = _batches.keys
          .where((id) => id != _bufferId && id != _reactorId)
          .take(_batches.length - batchLimit)
          .toList();
      for (final id in oldest) {
        _batches.remove(id);
      }
    }
  }

  void _publish({bool recordSamples = true}) {
    if (!_publishing) {
      _boundHistory();
      final previous = snapshot;
      final stale =
          now.difference(previous.observedAt).inSeconds >=
          parameters.freshnessSteps;
      final status = _disconnected
          ? TelemetryStatus.disconnected
          : stale
          ? TelemetryStatus.stale
          : TelemetryStatus.live;
      if (status != TelemetryStatus.live) {
        _alert(
          status == TelemetryStatus.stale ? 'stale_telemetry' : 'disconnected',
        );
      }
      final reportedEvents = [
        ...previous.events,
        ..._events.where(
          (e) =>
              e.kind == ProcessEventKind.command &&
              !previous.events.any((old) => old.id == e.id),
        ),
      ];
      if (reportedEvents.length > eventLimit) {
        reportedEvents.removeRange(0, reportedEvents.length - eventLimit);
      }
      snapshot = MachineSnapshot(
        deviceId: simulatedDeviceId,
        operatingMode: previous.operatingMode,
        source: DataSource.simulated,
        observedAt: previous.observedAt,
        subsystems: previous.subsystems,
        batches: previous.batches,
        samples: previous.samples,
        actuators: previous.actuators,
        events: reportedEvents,
        alerts: _alerts,
        telemetry: status,
        recentSamples: previous.recentSamples,
        classification: previous.classification,
        conveyor: previous.conveyor,
        readiness: previous.readiness,
        capabilities: capabilities,
        bufferCapacityGrams: parameters.capacityGrams,
        preparationTargetGrams: _preparationTarget,
        reactorReferences: _reactorReferences,
      );
      return;
    }
    final reactorSamples = recordSamples
        ? _reactorSamples()
        : snapshot.samples.where((s) => s.sensorId != 'buffer-weight').toList();
    final samples = [
      ...reactorSamples,
      _sample(
        'buffer-weight',
        SensorKind.weight,
        SensorUnit.grams,
        _buffer.organicGrams,
        _bufferId,
      ),
    ];
    if (recordSamples) {
      _control(reactorSamples);
      _filtered.clear();
      for (final sample in reactorSamples) {
        _filtered[sample.sensorId] = sample;
      }
      _history.addAll(samples);
    }
    if (reactorSamples.any(
      (sample) => sample.quality == SampleQuality.unavailable,
    )) {
      _alert('sensor_unavailable', Subsystem.reactor, _reactorId);
    } else {
      _resolve('sensor_unavailable');
    }
    _boundHistory();
    snapshot = MachineSnapshot(
      deviceId: simulatedDeviceId,
      operatingMode: operatingMode,
      source: DataSource.simulated,
      observedAt: now,
      subsystems: _states,
      batches: _batches.values,
      samples: samples,
      actuators: _actuators.values,
      events: _events,
      alerts: _alerts,
      bufferCapacityGrams: parameters.capacityGrams,
      preparationTargetGrams: _preparationTarget,
      reactorReferences: _reactorReferences,
      recentSamples: _history,
      classification: _classification,
      conveyor: switch (_reason(Subsystem.intake)) {
        'conveying' => ConveyorDirection.forward,
        'rejecting' => ConveyorDirection.reverse,
        _ => ConveyorDirection.stopped,
      },
      readiness: _readiness(reactorSamples),
      capabilities: capabilities,
    );
  }
}
