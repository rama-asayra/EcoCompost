import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/core/design_system/components.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/live_process/live_process.dart';
import 'package:ecocompost/features/live_process/process_overview.dart';
import 'package:ecocompost/features/machine_twin/twin_state.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/dashboard_test_app.dart';

Widget host(Widget child, [String language = 'en']) => MaterialApp(
  locale: Locale(language),
  theme: buildEcoTheme(locale: Locale(language)),
  supportedLocales: EcoLocalizations.supportedLocales,
  localizationsDelegates: EcoLocalizations.localizationsDelegates,
  home: child,
);

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  useReducedMotionForDashboardTests();

  test(
    'weight progress follows the reported target through verified dosing',
    () {
      final engine = SimulationEngine(scenario: SimulationScenario.dosing);
      for (var step = 0; step < 30; step++) {
        final report = ProcessOverview(engine.snapshot);
        final buffer = report.stage(Subsystem.buffer);
        final dosing = report.stage(Subsystem.dosing);
        expect(buffer.progress?.actual, buffer.sensor('buffer-weight')?.value);
        if (dosing.state?.reasonCode == 'dose_verified') {
          final progress = dosing.progress!;
          expect(progress.actual, progress.target);
          expect(dosing.batchId, '002');
          expect(report.stage(Subsystem.reactor).batchId, '001');
          return;
        }
        engine.advance();
      }
      fail('The deterministic dosing scenario never verified the dose');
    },
  );

  testWidgets(
    'every stage sheet opens and closes in Arabic at narrow width and 2x text',
    (tester) async {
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
      for (final subsystem in Subsystem.values) {
        await tapVisible(tester, find.byKey(ValueKey(subsystem)));
        final details = find.byType(ProcessStageDetails);
        expect(
          tester.widget<ProcessStageDetails>(details).stage.subsystem,
          subsystem,
        );
        expect(Directionality.of(tester.element(details)), TextDirection.rtl);
        Navigator.of(tester.element(details)).pop();
        await tester.pumpAndSettle();
        expect(details, findsNothing);
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'omitted hardware conveyor evidence is unavailable while explicit stopped is reported',
    (tester) async {
      final now = DateTime.utc(2026, 1, 1);
      Widget detail(ConveyorDirection? direction) {
        final snapshot = MachineSnapshot(
          deviceId: 'hardware',
          source: DataSource.hardware,
          observedAt: now,
          conveyor: direction,
          subsystems: {
            Subsystem.intake: SubsystemState(
              subsystem: Subsystem.intake,
              state: OperatingState.idle,
              updatedAt: now,
            ),
          },
        );
        return host(
          ProcessStageDetails(
            stage: ProcessOverview(snapshot).stage(Subsystem.intake),
            held: false,
          ),
        );
      }

      await tester.pumpWidget(detail(null));
      expect(find.text('Stopped'), findsNothing);
      expect(find.text('Unavailable'), findsWidgets);
      await tester.pumpWidget(detail(ConveyorDirection.stopped));
      expect(find.text('Stopped'), findsOneWidget);
    },
  );

  testWidgets(
    'disconnected actuator details preserve reported state and mark missing evidence',
    (tester) async {
      final now = DateTime.utc(2026, 1, 1);
      final snapshot = MachineSnapshot(
        deviceId: 'hardware',
        source: DataSource.hardware,
        observedAt: now,
        telemetry: TelemetryStatus.disconnected,
        subsystems: {
          Subsystem.reactor: SubsystemState(
            subsystem: Subsystem.reactor,
            state: OperatingState.active,
            updatedAt: now,
            batchId: '001',
          ),
        },
        actuators: [
          ActuatorState(
            kind: ActuatorKind.ventilationFan,
            commanded: ActuatorPosition.on,
            confirmed: ActuatorPosition.off,
            confirmedAt: now,
          ),
        ],
      );
      await tester.pumpWidget(
        host(
          ProcessStageDetails(
            stage: ProcessOverview(snapshot).stage(Subsystem.reactor),
            held: false,
          ),
        ),
      );
      final cards = tester
          .widgetList<EcoActuatorCard>(find.byType(EcoActuatorCard))
          .toList();
      expect(cards, hasLength(4));
      expect(
        cards.where((card) => card.title == 'Ventilation fan'),
        hasLength(1),
      );
      final fan = cards.singleWhere((card) => card.title == 'Ventilation fan');
      expect(fan.requested, contains('On'));
      expect(fan.confirmed, contains('Off'));
      expect(
        cards.singleWhere((card) => card.title == 'Mixer').confirmed,
        contains('Unavailable'),
      );
      expect(find.text('Device disconnected'), findsOneWidget);
      expect(find.text('Not installed'), findsOneWidget);
    },
  );

  test(
    'report keeps batch ownership, rejects mismatched data, and preserves event identity',
    () {
      final now = DateTime.utc(2026);
      final report = ProcessOverview(
        MachineSnapshot(
          deviceId: 'device-a',
          source: DataSource.hardware,
          observedAt: now,
          subsystems: {
            Subsystem.buffer: SubsystemState(
              subsystem: Subsystem.buffer,
              state: OperatingState.waiting,
              batchId: '002',
              updatedAt: now,
            ),
            Subsystem.reactor: SubsystemState(
              subsystem: Subsystem.reactor,
              state: OperatingState.completed,
              batchId: '001',
              updatedAt: now,
            ),
          },
          samples: [
            SensorSample(
              sensorId: 'buffer-weight',
              kind: SensorKind.weight,
              unit: SensorUnit.grams,
              observedAt: now,
              quality: SampleQuality.measured,
              value: 500,
              batchId: '001',
            ),
          ],
          preparationTargetGrams: 600,
          events: [
            ProcessEvent(
              id: 'old',
              subsystem: Subsystem.buffer,
              kind: ProcessEventKind.transition,
              batchId: '001',
              startedAt: now,
            ),
            ProcessEvent(
              id: 'new',
              subsystem: Subsystem.buffer,
              kind: ProcessEventKind.transition,
              batchId: '002',
              startedAt: now,
              endedAt: now.add(const Duration(seconds: 4)),
            ),
          ],
          alerts: [
            MachineAlert(
              id: 'old-alert',
              subsystem: Subsystem.buffer,
              batchId: '001',
              severity: AlertSeverity.warning,
              code: 'capacity_reached',
              raisedAt: now,
            ),
          ],
        ),
      );
      final buffer = report.stage(Subsystem.buffer);
      expect(buffer.batchId, '002');
      expect(buffer.state?.state, OperatingState.waiting);
      expect(report.stage(Subsystem.reactor).batchId, '001');
      expect(buffer.sensor('buffer-weight'), isNull);
      expect(buffer.progress, isNull);
      expect(buffer.alerts, isEmpty);
      expect(buffer.events.single.id, 'new');
      expect(buffer.events.single.startedAt, now);
      expect(buffer.events.single.endedAt, now.add(const Duration(seconds: 4)));
      expect(report.recentEvents.map((event) => event.id), ['new', 'old']);
      expect(report.recentEvents.map((event) => event.batchId), ['002', '001']);
    },
  );

  test('interlocked, waiting and fault stages remain independent', () {
    final engine = SimulationEngine(scenario: SimulationScenario.dosingFailure);
    for (var i = 0; i < 40; i++) {
      engine.advance();
    }
    var report = ProcessOverview(engine.snapshot);
    expect(report.stage(Subsystem.intake).state?.state, OperatingState.blocked);
    expect(report.stage(Subsystem.dosing).state?.state, OperatingState.fault);
    expect(report.stage(Subsystem.dosing).progress?.actual, greaterThan(0));
    expect(
      report.stage(Subsystem.reactor).state?.state,
      OperatingState.completed,
    );
    final waiting = SimulationEngine(
      scenario: SimulationScenario.blockedTransfer,
    );
    for (var i = 0; i < 10; i++) {
      waiting.advance();
    }
    report = ProcessOverview(waiting.snapshot);
    expect(
      report.stage(Subsystem.transfer).state?.reasonCode,
      'reactor_occupied',
    );
    expect(report.stage(Subsystem.transfer).batchId, '002');
    expect(report.stage(Subsystem.reactor).batchId, '001');
    expect(
      report
          .stage(Subsystem.intake)
          .intakeInterlocks
          .map((state) => state.reasonCode),
      contains('reactor_occupied'),
    );
  });

  testWidgets('Home and Digital Twin reach Process and the seven stage cards', (
    tester,
  ) async {
    final controller = SimulationController();
    await tester.pumpWidget(
      host(Dashboard(ar: false, toggle: () {}, controller: controller)),
    );
    await tapVisible(tester, find.text('Live process'));
    final screen = find.byType(LiveProcess);
    expect(screen, findsOneWidget);
    for (final stage in Subsystem.values) {
      expect(
        find.descendant(of: screen, matching: find.byKey(ValueKey(stage))),
        findsOneWidget,
      );
    }
    await tapVisible(
      tester,
      find.widgetWithText(NavigationDestination, 'Home'),
    );
    await tapVisible(tester, find.byKey(const ValueKey(TwinComponent.intake)));
    await tapVisible(tester, find.text('Open Process'));
    expect(screen, findsOneWidget);
    final beforePause = controller.snapshot.observedAt;
    controller.setRunning(false);
    await tester.pump(const Duration(seconds: 3));
    expect(controller.snapshot.observedAt, beforePause);
    expect(find.text('Last recorded simulation snapshot'), findsOneWidget);
    controller.setRunning(true);
    await tester.pump(const Duration(seconds: 1));
    expect(controller.snapshot.observedAt.isAfter(beforePause), isTrue);
    expect(find.text('Simulated telemetry live'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets(
    'reactor detail distinguishes pending and confirmed states, optional oxygen, and stale readings',
    (tester) async {
      final engine = SimulationEngine(
        scenario: SimulationScenario.staleTelemetry,
      );
      Widget detail() => host(
        ProcessStageDetails(
          stage: ProcessOverview(engine.snapshot).stage(Subsystem.reactor),
          held: false,
        ),
      );
      await tester.pumpWidget(detail());
      expect(find.text('Not installed'), findsOneWidget);
      expect(find.text('Pending confirmation'), findsWidgets);
      engine.advance();
      await tester.pumpWidget(detail());
      expect(find.textContaining('Confirmed'), findsWidgets);
      for (var i = 0; i < 10; i++) {
        engine.advance();
      }
      await tester.pumpWidget(detail());
      expect(find.text('Stale telemetry'), findsWidgets);
    },
  );

  testWidgets(
    'missing telemetry renders at narrow Arabic RTL widths with large text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final report = ProcessOverview(
        MachineSnapshot(
          deviceId: 'empty',
          source: DataSource.hardware,
          observedAt: DateTime.utc(2026),
          subsystems: {},
        ),
      );
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: LiveProcess(overview: report, onOpenStage: (_) {}),
            ),
          ),
          'ar',
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(LiveProcess));
      final s = EcoLocalizations.of(context);
      expect(Directionality.of(context), TextDirection.rtl);
      expect(find.text(s.unavailable), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );
}
