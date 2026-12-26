import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/reactor/reactor_monitoring.dart';
import 'package:ecocompost/features/reactor/reactor_overview.dart';
import 'package:ecocompost/features/reactor/trend_painter.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'live_process_test.dart' show host, tapVisible;
import 'support/dashboard_test_app.dart';

void main() {
  useReducedMotionForDashboardTests();
  test('installed channels, paired probes and adapter thresholds', () {
    final view = ReactorOverview(
      SimulationEngine(
        scenario: SimulationScenario.lowOxygen,
        capabilities: const DeviceCapabilities(oxygenInstalled: true),
        parameters: const SimulationParameters(
          monitoringMoistureMaximum: 50,
          monitoringTemperatureDifferenceMaximum: 1,
        ),
      ).snapshot,
    );
    expect(view.channels, ReactorChannel.values);
    for (final c in view.channels) {
      expect(view.current(c)?.unit, c.unit);
    }
    expect(view.temperatureDifference!.value, closeTo(1.3, .001));
    expect(
      view.temperatureDifference!.value,
      greaterThan(view.differenceLimit!),
    );
    expect(view.condition(ReactorChannel.moisture), ReactorCondition.above);
    expect(view.condition(ReactorChannel.oxygen), ReactorCondition.below);
    expect(
      view.condition(ReactorChannel.firstTemperature),
      ReactorCondition.below,
    );
    for (final (scenario, channel, condition) in [
      (
        SimulationScenario.highTemperature,
        ReactorChannel.secondTemperature,
        ReactorCondition.above,
      ),
      (
        SimulationScenario.lowMoisture,
        ReactorChannel.moisture,
        ReactorCondition.below,
      ),
      (
        SimulationScenario.highAmmonia,
        ReactorChannel.ammonia,
        ReactorCondition.above,
      ),
      (
        SimulationScenario.sensorUnavailable,
        ReactorChannel.moisture,
        ReactorCondition.unavailable,
      ),
    ]) {
      expect(
        ReactorOverview(
          SimulationEngine(scenario: scenario).snapshot,
        ).condition(channel),
        condition,
      );
    }
  });
  test(
    'hardware rejects simulated, other-batch and raw engineering evidence',
    () {
      final now = DateTime.utc(2026);
      SensorSample sample(
        String id,
        SampleQuality quality,
        SensorUnit unit, {
        int age = 0,
      }) => SensorSample(
        sensorId: 'moisture',
        kind: SensorKind.moisture,
        unit: unit,
        observedAt: now.subtract(Duration(seconds: age)),
        quality: quality,
        value: quality == SampleQuality.unavailable ? null : 99,
        batchId: id,
      );
      final view = ReactorOverview(
        MachineSnapshot(
          deviceId: 'B',
          source: DataSource.hardware,
          observedAt: now,
          subsystems: {
            Subsystem.reactor: SubsystemState(
              subsystem: Subsystem.reactor,
              state: OperatingState.active,
              updatedAt: now,
              batchId: 'b',
            ),
          },
          samples: [
            sample('b', SampleQuality.measured, SensorUnit.raw),
            sample('b', SampleQuality.simulated, SensorUnit.percent),
            sample('a', SampleQuality.measured, SensorUnit.percent),
          ],
          recentSamples: [
            sample('b', SampleQuality.unavailable, SensorUnit.percent, age: 1),
            sample('b', SampleQuality.measured, SensorUnit.percent, age: 2),
          ],
        ),
      );
      const c = ReactorChannel.moisture;
      expect(view.history(c).map((x) => view.engineeringValue(x, c)), [
        99,
        null,
        null,
      ]);
      expect(view.condition(c), ReactorCondition.unavailable);
      expect(view.temperatureDifference, isNull);
      expect(view.verified, isFalse);
    },
  );
  test('history and readiness reset across reactor ownership changes', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.verifiedDischarge,
    );
    var verified = false;
    for (var i = 0; i < 120; i++) {
      final view = ReactorOverview(engine.snapshot);
      verified |= view.verified;
      if (view.batchId == '002') {
        expect(verified, isTrue);
        expect(view.history(ReactorChannel.weight).map((x) => x.batchId), [
          '002',
        ]);
        expect(view.durationEvidence, ReactorEvidence.insufficient);
        expect(view.verified, isFalse);
        return;
      }
      engine.advance();
    }
    fail('No second reactor batch');
  });
  test('stability requires full window and cannot verify maturity', () {
    final e = SimulationEngine();
    expect(
      ReactorOverview(e.snapshot).durationEvidence,
      ReactorEvidence.insufficient,
    );
    for (var i = 0; i < 10; i++) {
      e.advance();
    }
    final v = ReactorOverview(e.snapshot);
    expect(v.processingDuration, const Duration(seconds: 10));
    expect(v.stability(ReactorChannel.weight), ReactorEvidence.unsatisfied);
    expect(
      v.evidence(ReadinessCriterion.oxygen),
      ReactorEvidence.notApplicable,
    );
    for (var i = 0; i < 60; i++) {
      e.advance();
    }
    final complete = ReactorOverview(e.snapshot);
    expect(
      complete.stability(ReactorChannel.weight),
      ReactorEvidence.satisfied,
    );
    expect(complete.verified, isFalse);
  });
  for (final scenario in [
    SimulationScenario.staleTelemetry,
    SimulationScenario.disconnected,
  ]) {
    test('$scenario freezes recorded history', () {
      final e = SimulationEngine(scenario: scenario);
      for (var i = 0; i < 10; i++) {
        e.advance();
      }
      final v = ReactorOverview(e.snapshot);
      expect(v.recorded, isTrue);
      expect(v.history(ReactorChannel.weight), hasLength(3));
      expect(
        v.snapshot.telemetry,
        scenario == SimulationScenario.disconnected
            ? TelemetryStatus.disconnected
            : TelemetryStatus.stale,
      );
    });
  }
  testWidgets('Process opens Arabic Reactor at 320px and double text size', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = SimulationController(active: false);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      host(Dashboard(ar: true, toggle: () {}, controller: controller), 'ar'),
    );
    final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
    await tester.tap(find.widgetWithText(NavigationDestination, s.process));
    await tester.pumpAndSettle();
    await tapVisible(tester, find.byKey(const ValueKey(Subsystem.reactor)));
    await tapVisible(tester, find.text(s.twinOpenReactor));
    expect(
      Directionality.of(tester.element(find.byType(ReactorMonitoring))),
      TextDirection.rtl,
    );
    expect(find.text(s.reactorMaturity), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'pause and resume keep device history and independent confirmations',
    (tester) async {
      final a = SimulationController(deviceId: 'A');
      final b = SimulationController(deviceId: 'B', active: false);
      addTearDown(a.dispose);
      addTearDown(b.dispose);
      a.setRunning(false);
      await tester.pumpWidget(
        host(Dashboard(ar: false, toggle: () {}, controller: a)),
      );
      await tester.tap(find.widgetWithText(NavigationDestination, 'Reactor'));
      await tester.pumpAndSettle();
      ReactorOverview view() => tester
          .widget<ReactorMonitoring>(find.byType(ReactorMonitoring))
          .overview;
      expect(view().held, isTrue);
      expect(
        view().actuator(ActuatorKind.ventilationFan)?.commanded,
        isNotNull,
      );
      expect(view().actuator(ActuatorKind.ventilationFan)?.confirmed, isNull);
      a.setRunning(true);
      await tester.pump(const Duration(seconds: 32));
      await tester.pump();
      expect(view().held, isFalse);
      expect(
        view().actuator(ActuatorKind.ventilationFan)?.confirmed,
        isNotNull,
      );
      expect(find.text('Last 30 seconds'), findsOneWidget);
      expect(
        ReactorOverview(b.snapshot).history(ReactorChannel.weight),
        hasLength(1),
      );
      final chart = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((w) => w.painter)
          .whereType<TrendPainter>()
          .single;
      expect(chart.series, hasLength(2));
      expect(chart.series.first.points, hasLength(33));
      a.setRunning(false);
      await tester.pumpWidget(
        host(Dashboard(ar: false, toggle: () {}, controller: b)),
      );
      expect(view().snapshot.deviceId, 'B');
      expect(view().history(ReactorChannel.weight), hasLength(1));
    },
  );
}
