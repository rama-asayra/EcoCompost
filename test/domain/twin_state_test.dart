import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/machine_twin/twin_state.dart';
import 'package:flutter_test/flutter_test.dart';

TwinState project(SimulationEngine engine, {bool held = false}) =>
    TwinState(engine.snapshot, held: held);

void advance(SimulationEngine engine, int steps) {
  for (var i = 0; i < steps; i++) {
    engine.advance();
  }
}

void main() {
  test(
    'conveyor direction, press action, and load cells reflect concurrent batches',
    () {
      final engine = SimulationEngine();
      expect(project(engine).bufferFill, 0);
      advance(engine, 2);
      expect(project(engine).conveyor, ConveyorDirection.forward);
      expect(project(engine).moving(TwinComponent.conveyor), isTrue);
      advance(engine, 2);
      expect(project(engine).moving(TwinComponent.press), isTrue);
      advance(engine, 2);
      final state = project(engine);
      expect(state.batch(TwinComponent.buffer)?.id, '002');
      expect(state.batch(TwinComponent.reactor)?.id, '001');
      expect(state.bufferFill, .25);
      final rejection = SimulationEngine(
        scenario: SimulationScenario.rejection,
      );
      advance(rejection, 2);
      expect(project(rejection).conveyor, ConveyorDirection.reverse);
      expect(project(rejection).moving(TwinComponent.press), isFalse);
    },
  );

  test(
    'dosing activity ends on verification and an occupied reactor blocks transfer',
    () {
      final engine = SimulationEngine(scenario: SimulationScenario.dosing);
      advance(engine, 4);
      expect(project(engine).moving(TwinComponent.dosing), isTrue);
      advance(engine, 6);
      final state = project(engine);
      expect(state.moving(TwinComponent.dosing), isFalse);
      expect(state.stage(TwinComponent.dosing)?.reasonCode, 'dose_verified');
      expect(
        state.stage(TwinComponent.transfer)?.reasonCode,
        'reactor_occupied',
      );
      expect(state.confirmation(TwinComponent.transfer), isNull);
    },
  );

  test(
    'material transfer requires the matching confirmation and moves batch ownership',
    () {
      final engine = SimulationEngine(scenario: SimulationScenario.transfer);
      while (project(engine).stage(TwinComponent.transfer)?.reasonCode !=
              'transferring' &&
          engine.step < 40) {
        engine.advance();
      }
      expect(project(engine).confirmation(TwinComponent.transfer), isNull);
      expect(project(engine).batch(TwinComponent.reactor), isNull);
      advance(engine, 2);
      expect(
        project(engine).confirmation(TwinComponent.transfer)?.batchId,
        '002',
      );
      expect(project(engine).batch(TwinComponent.reactor)?.id, '002');
      expect(project(engine).batch(TwinComponent.buffer)?.id, '003');
      engine.advance();
      expect(project(engine).confirmation(TwinComponent.transfer), isNull);
    },
  );

  test(
    'high temperature fan rotates after confirmation and shares concurrent demands',
    () {
      final engine = SimulationEngine(
        scenario: SimulationScenario.highTemperature,
      );
      final pending = project(engine);
      expect(pending.pending(TwinComponent.fan), isTrue);
      expect(pending.moving(TwinComponent.fan), isFalse);
      engine.advance();
      final running = project(engine);
      expect(running.moving(TwinComponent.fan), isTrue);
      expect(
        running
            .actuator(TwinComponent.fan)
            ?.demands
            .map((demand) => demand.reason),
        containsAll([
          ControlReason.highTemperature,
          ControlReason.periodicAeration,
        ]),
      );
      expect(project(engine, held: true).moving(TwinComponent.fan), isFalse);
    },
  );

  test(
    'a reported request alone cannot start the sprayer or any reactor actuator',
    () {
      for (final part in [
        TwinComponent.reactor,
        TwinComponent.heating,
        TwinComponent.sprayer,
        TwinComponent.fan,
      ]) {
        final base = SimulationEngine().snapshot;
        final state = TwinState(
          MachineSnapshot(
            deviceId: base.deviceId,
            source: base.source,
            observedAt: base.observedAt,
            subsystems: base.subsystems,
            samples: base.samples,
            actuators: [
              ActuatorState(
                kind: part.actuator!,
                commanded: ActuatorPosition.on,
                confirmed: ActuatorPosition.off,
              ),
            ],
          ),
          held: false,
        );
        expect(state.pending(part), isTrue);
        expect(state.moving(part), isFalse);
      }
    },
  );

  test(
    'processing complete, locked output, and confirmed discharge remain distinct',
    () {
      final unverified = SimulationEngine(
        scenario: SimulationScenario.unverifiedMaturity,
      );
      advance(unverified, 60);
      expect(
        project(unverified).batch(TwinComponent.reactor)?.maturity,
        MaturityStatus.unverified,
      );
      expect(
        project(unverified).stage(TwinComponent.output)?.state,
        OperatingState.blocked,
      );
      expect(project(unverified).confirmation(TwinComponent.output), isNull);
      final verified = SimulationEngine(
        scenario: SimulationScenario.verifiedDischarge,
      );
      while (project(verified).stage(TwinComponent.output)?.reasonCode !=
              'discharged' &&
          verified.step < 90) {
        expect(project(verified).confirmation(TwinComponent.output), isNull);
        verified.advance();
      }
      expect(
        project(verified).confirmation(TwinComponent.output)?.outputGrams,
        greaterThan(0),
      );
      expect(
        project(verified).batch(TwinComponent.output)?.maturity,
        MaturityStatus.verified,
      );
      expect(
        project(verified, held: true).confirmation(TwinComponent.output),
        isNull,
      );
    },
  );

  test('stale, disconnected, and unavailable samples never animate', () {
    for (final scenario in [
      SimulationScenario.staleTelemetry,
      SimulationScenario.disconnected,
    ]) {
      final engine = SimulationEngine(scenario: scenario);
      advance(engine, 12);
      final state = project(engine);
      expect(state.live, isFalse);
      expect(TwinComponent.values.any(state.moving), isFalse);
    }
    final snapshot = MachineSnapshot(
      deviceId: 'empty',
      source: DataSource.simulated,
      observedAt: DateTime.utc(2026),
      subsystems: {},
      conveyor: ConveyorDirection.forward,
    );
    final empty = TwinState(snapshot, held: false);
    expect(empty.live, isFalse);
    expect(empty.bufferFill, isNull);
    expect(empty.conveyor, ConveyorDirection.stopped);
  });

  test(
    'devices retain independent actuator, batch, and optional oxygen data',
    () {
      final first = SimulationRepository(deviceId: 'first')
        ..reset(SimulationScenario.lowOxygen);
      final second = SimulationRepository(deviceId: 'second');
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      final left = TwinState(first.snapshot, held: false);
      final right = TwinState(second.snapshot, held: false);
      expect(left.snapshot.deviceId, 'first');
      expect(right.snapshot.deviceId, 'second');
      expect(left.sensor('oxygen')?.value, isNotNull);
      expect(right.sensor('oxygen'), isNull);
      expect(right.snapshot.capabilities.oxygenInstalled, isFalse);
    },
  );
}
