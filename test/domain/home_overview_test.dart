import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/home/home_overview.dart';
import 'package:flutter_test/flutter_test.dart';

SimulationEngine engine([
  SimulationScenario scenario = SimulationScenario.normal,
  int steps = 0,
]) {
  final result = SimulationEngine(scenario: scenario);
  for (var i = 0; i < steps; i++) {
    result.advance();
  }
  return result;
}

HomeOverview view([
  SimulationScenario scenario = SimulationScenario.normal,
  int steps = 0,
]) => HomeOverview(engine(scenario, steps).snapshot, held: false);

void main() {
  test('count distinguishes an empty assigned buffer from concurrent work', () {
    final initial = view();
    expect(initial.buffer?.id, '002');
    expect(initial.reactor?.id, '001');
    expect(initial.bufferEmpty, isTrue);
    expect(initial.activeBatchCount, 1);
    final occupied = view(SimulationScenario.occupiedBuffer);
    expect(occupied.bufferEmpty, isFalse);
    expect(occupied.activeBatchCount, 2);
    expect(occupied.machineStatus, OperatingState.active);
    final concurrent = view(SimulationScenario.normal, 2);
    expect(
      concurrent.running.map((state) => state.subsystem),
      containsAll([Subsystem.intake, Subsystem.reactor]),
    );
  });

  test(
    'dosing and blocked transfer use their authoritative stage and target',
    () {
      final dosing = view(SimulationScenario.dosing, 4);
      expect(dosing.stage(Subsystem.dosing)?.state, OperatingState.active);
      expect(dosing.buffer?.sawdustTargetGrams, greaterThan(0));
      expect(
        dosing.snapshot.preparationTargetGrams,
        const SimulationParameters().preparationGrams,
      );
      final capacity = view(SimulationScenario.capacity);
      expect(
        capacity.snapshot.preparationTargetGrams,
        capacity.snapshot.bufferCapacityGrams,
      );
      final blocked = view(SimulationScenario.blockedTransfer, 10);
      expect(blocked.operations, contains(blocked.stage(Subsystem.transfer)));
      expect(blocked.stage(Subsystem.transfer)?.reasonCode, 'reactor_occupied');
    },
  );

  test('warning reasons and sensor availability come from the simulator', () {
    expect(
      view(SimulationScenario.highTemperature).environmentalWarnings,
      contains(ControlReason.highTemperature),
    );
    expect(
      view(SimulationScenario.lowMoisture).environmentalWarnings,
      contains(ControlReason.lowMoisture),
    );
    final ammonia = view(SimulationScenario.highAmmonia);
    expect(ammonia.environmentalWarnings, contains(ControlReason.highAmmonia));
    final fan = ammonia.activeActuators
        .where((state) => state.kind == ActuatorKind.ventilationFan)
        .single;
    expect(
      fan.demands.map((demand) => demand.reason),
      containsAll([ControlReason.highAmmonia, ControlReason.periodicAeration]),
    );
    expect(ammonia.pending(fan), isTrue);
    final missing = view(SimulationScenario.sensorUnavailable);
    expect(missing.sample('moisture')?.quality, SampleQuality.unavailable);
    expect(
      missing.openAlerts.map((alert) => alert.code),
      contains('sensor_unavailable'),
    );
    expect(view().sample('oxygen'), isNull);
    final repository = SimulationRepository();
    addTearDown(repository.dispose);
    repository.reset(SimulationScenario.oxygenUnavailable);
    final oxygen = HomeOverview(repository.snapshot, held: false);
    expect(oxygen.snapshot.capabilities.oxygenInstalled, isTrue);
    expect(oxygen.sample('oxygen')?.value, isNull);
  });

  test(
    'recorded, stale, disconnected and unavailable telemetry are distinct',
    () {
      final live = view();
      expect(live.telemetry, HomeTelemetry.live);
      expect(
        HomeOverview(live.snapshot, held: true).telemetry,
        HomeTelemetry.recorded,
      );
      expect(
        view(SimulationScenario.staleTelemetry, 10).telemetry,
        HomeTelemetry.stale,
      );
      expect(
        view(SimulationScenario.disconnected, 10).telemetry,
        HomeTelemetry.disconnected,
      );
      final empty = MachineSnapshot(
        deviceId: 'empty',
        source: DataSource.hardware,
        observedAt: DateTime.utc(2026),
        subsystems: {},
      );
      final unavailable = HomeOverview(empty, held: false);
      expect(unavailable.telemetry, HomeTelemetry.unavailable);
      expect(unavailable.operations, isEmpty);
      expect(unavailable.activeActuators, isEmpty);
      expect(unavailable.activeBatchCount, 0);
    },
  );

  test(
    'restored device retains reported state without affecting another device',
    () {
      final first = SimulationRepository(deviceId: 'one');
      final second = SimulationRepository(deviceId: 'two');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      first.reset(SimulationScenario.highTemperature);
      first.advance();
      final restored = SimulationRepository(
        deviceId: 'one',
        checkpoint: first.checkpoint(),
      );
      addTearDown(restored.dispose);
      expect(restored.restored, isTrue);
      expect(
        restored.snapshot.preparationTargetGrams,
        first.snapshot.preparationTargetGrams,
      );
      expect(
        HomeOverview(restored.snapshot, held: true).telemetry,
        HomeTelemetry.recorded,
      );
      expect(
        HomeOverview(restored.snapshot, held: true).environmentalWarnings,
        contains(ControlReason.highTemperature),
      );
      expect(
        HomeOverview(second.snapshot, held: false).environmentalWarnings,
        isNot(contains(ControlReason.highTemperature)),
      );
    },
  );

  test('processing completion and verified discharge remain distinct', () {
    final unverified = view(SimulationScenario.unverifiedMaturity, 60);
    expect(unverified.reactor?.stage, BatchStage.processed);
    expect(unverified.reactor?.maturity, MaturityStatus.unverified);
    expect(
      unverified.stage(Subsystem.output)?.reasonCode,
      'maturity_unverified',
    );
    final verified = view(SimulationScenario.verifiedDischarge, 60);
    final discharged = verified.snapshot.batches.firstWhere(
      (batch) => batch.id == '001',
    );
    expect(discharged.stage, BatchStage.discharged);
    expect(discharged.maturity, MaturityStatus.verified);
    expect(verified.recentActions.length, lessThanOrEqualTo(3));
  });
}
