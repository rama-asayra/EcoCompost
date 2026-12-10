import 'package:ecocompost/data/simulation/reactor_control.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:flutter_test/flutter_test.dart';

ActuatorState fan(MachineSnapshot snapshot) => snapshot.actuators.singleWhere(
  (state) => state.kind == ActuatorKind.ventilationFan,
);

void advance(SimulationEngine engine, int steps) {
  for (var i = 0; i < steps; i++) {
    engine.advance();
  }
}

void main() {
  test(
    'default capability omits oxygen samples and labels readiness not measured',
    () async {
      final repository = SimulationRepository();
      addTearDown(repository.dispose);
      final snapshot = await repository
          .watchSnapshots(SimulationEngine.deviceId)
          .first;
      expect(snapshot.capabilities.oxygenInstalled, isFalse);
      expect(
        snapshot.readiness[ReadinessCriterion.oxygen],
        CriterionStatus.notMeasured,
      );
      expect(
        snapshot.samples
            .where((sample) => sample.kind == SensorKind.temperature)
            .map((sample) => sample.sensorId),
        ['temperature-1', 'temperature-2'],
      );
      expect(
        snapshot.samples.where((sample) => sample.kind == SensorKind.oxygen),
        isEmpty,
      );
      expect(
        await repository.loadSensorHistory(
          deviceId: SimulationEngine.deviceId,
          sensorId: 'oxygen',
          from: DateTime.utc(2025),
          to: DateTime.utc(2027),
        ),
        isEmpty,
      );
      expect(snapshot.actuators, hasLength(4));
      expect(
        fan(snapshot).demands.single.reason,
        ControlReason.periodicAeration,
      );
      expect(
        snapshot.actuators
            .singleWhere((state) => state.kind == ActuatorKind.mixer)
            .demands
            .single
            .reason,
        ControlReason.periodicMixing,
      );
    },
  );

  test(
    'optional scenarios distinguish installed low readings and sensor fault',
    () {
      final repository = SimulationRepository();
      addTearDown(repository.dispose);
      repository.reset(SimulationScenario.lowOxygen);
      expect(repository.snapshot.capabilities.oxygenInstalled, isTrue);
      expect(
        repository.snapshot.readiness[ReadinessCriterion.oxygen],
        CriterionStatus.unmet,
      );
      expect(
        fan(repository.snapshot).demands.map((demand) => demand.reason),
        contains(ControlReason.lowOxygen),
      );
      repository.reset(SimulationScenario.oxygenUnavailable);
      expect(repository.snapshot.capabilities.oxygenInstalled, isTrue);
      final oxygen = repository.snapshot.samples.singleWhere(
        (sample) => sample.kind == SensorKind.oxygen,
      );
      expect(oxygen.quality, SampleQuality.unavailable);
      expect(oxygen.value, isNull);
      expect(
        repository.snapshot.readiness[ReadinessCriterion.sensorsAvailable],
        CriterionStatus.unmet,
      );
      expect(
        repository.snapshot.readiness[ReadinessCriterion.oxygen],
        CriterionStatus.notMeasured,
      );
      expect(
        fan(repository.snapshot).demands.single.reason,
        ControlReason.periodicAeration,
      );
      repository.reset();
      expect(repository.snapshot.capabilities.oxygenInstalled, isFalse);
    },
  );

  test('overlapping fan demands survive either individual rule releasing', () {
    final gas = SimulationEngine(scenario: SimulationScenario.highAmmonia);
    expect(fan(gas.snapshot).demands.map((demand) => demand.reason), [
      ControlReason.highAmmonia,
      ControlReason.periodicAeration,
    ]);
    advance(gas, 4);
    expect(fan(gas.snapshot).demands.single.reason, ControlReason.highAmmonia);
    expect(fan(gas.snapshot).confirmed, ActuatorPosition.on);
    expect(fan(gas.snapshot).commanded, ActuatorPosition.on);

    final periodic = SimulationEngine(
      scenario: SimulationScenario.highAmmonia,
      parameters: const SimulationParameters(ventilationRunSteps: 11),
    );
    advance(periodic, 10);
    expect(
      fan(periodic.snapshot).demands.single.reason,
      ControlReason.periodicAeration,
    );
    expect(fan(periodic.snapshot).confirmed, ActuatorPosition.on);
    expect(fan(periodic.snapshot).commanded, ActuatorPosition.on);
  });

  test('new fan demand supersedes an unconfirmed stop', () {
    final engine = SimulationEngine(
      parameters: const SimulationParameters(
        ventilationRunSteps: 3,
        ventilationIntervalSteps: 4,
        minimumOnSteps: 0,
      ),
    );
    advance(engine, 3);
    expect(fan(engine.snapshot).commanded, ActuatorPosition.off);
    expect(fan(engine.snapshot).confirmed, ActuatorPosition.on);
    engine.advance();
    expect(fan(engine.snapshot).commanded, ActuatorPosition.on);
    expect(fan(engine.snapshot).confirmed, ActuatorPosition.on);
    expect(
      engine.events.any(
        (event) =>
            event.reasonCode == 'control_request_superseded' &&
            event.actuator?.kind == ActuatorKind.ventilationFan,
      ),
      isTrue,
    );
  });

  test('fan holds minimum on and off durations from confirmation', () {
    final engine = SimulationEngine(
      parameters: const SimulationParameters(
        ventilationRunSteps: 2,
        ventilationIntervalSteps: 7,
        minimumOnSteps: 3,
        minimumOffSteps: 4,
      ),
    );
    advance(engine, 3);
    expect(fan(engine.snapshot).demands, isEmpty);
    expect(fan(engine.snapshot).commanded, ActuatorPosition.on);
    engine.advance();
    expect(fan(engine.snapshot).commanded, ActuatorPosition.off);
    engine.advance();
    expect(fan(engine.snapshot).confirmed, ActuatorPosition.off);
    advance(engine, 2);
    expect(
      fan(engine.snapshot).demands.single.reason,
      ControlReason.periodicAeration,
    );
    expect(fan(engine.snapshot).commanded, ActuatorPosition.off);
    advance(engine, 7);
    expect(fan(engine.snapshot).commanded, ActuatorPosition.on);
  });

  test(
    'ammonia hysteresis holds through the deadband and resets after release',
    () {
      final control = ReactorControl(const SimulationParameters());
      List<ControlDemand> demands(double value) => control.evaluate(
        [
          SensorSample(
            sensorId: 'ammonia',
            kind: SensorKind.ammonia,
            unit: SensorUnit.partsPerMillion,
            observedAt: DateTime.utc(2026),
            quality: SampleQuality.simulated,
            value: value,
          ),
        ],
        age: 5,
        processing: true,
      )[ActuatorKind.ventilationFan]!;
      expect(demands(13), isEmpty);
      expect(demands(15).single.threshold, 14);
      expect(demands(13).single.threshold, 12);
      expect(demands(11), isEmpty);
      expect(demands(13), isEmpty);
    },
  );

  test(
    'filter is configurable and leaves gravimetric interlocks untouched',
    () {
      final filtered = SimulationEngine()..advance();
      final unfiltered = SimulationEngine(
        parameters: const SimulationParameters(sensorFilterAlpha: 1),
      )..advance();
      double? reading(SimulationEngine engine, String id) => engine
          .snapshot
          .samples
          .singleWhere((sample) => sample.sensorId == id)
          .value;
      expect(reading(filtered, 'temperature-1'), closeTo(39.375, .0001));
      expect(reading(unfiltered, 'temperature-1'), 39.75);
      expect(
        reading(filtered, 'reactor-weight'),
        reading(unfiltered, 'reactor-weight'),
      );
      expect(
        reading(filtered, 'buffer-weight'),
        reading(unfiltered, 'buffer-weight'),
      );
    },
  );

  test('readiness policy can explicitly require oxygen when unmeasured', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.verifiedDischarge,
      parameters: const SimulationParameters(requireOxygenForDischarge: true),
    );
    advance(engine, 70);
    expect(
      engine.snapshot.readiness[ReadinessCriterion.oxygen],
      CriterionStatus.notMeasured,
    );
    expect(
      engine.snapshot.readiness[ReadinessCriterion.verificationEvidence],
      CriterionStatus.met,
    );
    expect(
      engine.snapshot.subsystems[Subsystem.output]!.reasonCode,
      'readiness_blocked',
    );
    expect(
      engine.snapshot.batches
          .firstWhere((batch) => batch.id == '001')
          .outputGrams,
      isNull,
    );
  });
}
