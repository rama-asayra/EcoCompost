import 'package:ecocompost/core/design_system/components.dart';
import 'package:ecocompost/data/mock/mock_device_services.dart';
import 'package:ecocompost/data/simulation/batch_archive.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/devices.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/control/control_maintenance.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/devices/add_device_screen.dart';
import 'package:ecocompost/features/devices/device_management_controller.dart';
import 'package:ecocompost/features/history/history_screen.dart';
import 'package:ecocompost/features/reactor/reactor_monitoring.dart';
import 'package:ecocompost/features/reactor/reactor_overview.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'live_process_test.dart' show host, tapVisible;
import 'support/dashboard_test_app.dart';
import 'support/memory_demo_preferences.dart';

void main() {
  useReducedMotionForDashboardTests();
  for (final language in ['en', 'ar']) {
    testWidgets('pairing titles and live name validation ($language)', (
      tester,
    ) async {
      final repository = MockDeviceRepository(latency: Duration.zero);
      repository.pair('owner', const PairingCandidate('ECO-001'), 'Existing');
      final devices = DeviceManagementController(repository, 'owner');
      addTearDown(devices.dispose);
      await tester.pumpWidget(
        host(
          AddDeviceScreen(
            devices: devices,
            provisioning: const MockProvisioningService(latency: Duration.zero),
            onClose: () {},
            onOpen: (_) {},
          ),
          language,
        ),
      );
      final s = EcoLocalizations.of(
        tester.element(find.byType(AddDeviceScreen)),
      );
      final code = find.byKey(const ValueKey('pairing-code'));
      for (final pair in [
        ('bad-code', s.invalidDeviceCodeTitle),
        ('ECO-001', s.deviceAlreadyPairedTitle),
      ]) {
        await tester.enterText(code, pair.$1);
        final button = find.widgetWithText(
          FilledButton,
          find.byType(EcoErrorState).evaluate().isEmpty
              ? s.discoverDevice
              : s.retryAction,
        );
        await tapVisible(tester, button);
        expect(
          tester.widget<EcoErrorState>(find.byType(EcoErrorState)).title,
          pair.$2,
        );
        expect(find.text(s.errorTitle), findsNothing);
      }
      await tester.enterText(code, 'ECO-002');
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, s.retryAction),
      );
      await tapVisible(
        tester,
        find.widgetWithText(FilledButton, s.confirmPairing),
      );
      expect(find.text(s.requiredField), findsOneWidget);
      final name = find.byKey(const ValueKey('pairing-name'));
      await tester.ensureVisible(name);
      await tester.enterText(name, 'Garden');
      await tester.pump();
      expect(find.text(s.requiredField), findsNothing);
      expect(tester.takeException(), isNull);
    });
    testWidgets(
      'reactor hides absent oxygen and Control has one short title ($language)',
      (tester) async {
        final controller = SimulationController(active: false);
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            Dashboard(
              ar: language == 'ar',
              toggle: () {},
              controller: controller,
            ),
            language,
          ),
        );
        final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
        await tapVisible(
          tester,
          find.widgetWithText(NavigationDestination, s.reactor),
        );
        expect(find.text(s.oxygenSymbol), findsNothing);
        expect(find.text(s.oxygen), findsNothing);
        expect(find.text(s.actuatorStatus), findsOneWidget);
        final view = tester
            .widget<ReactorMonitoring>(find.byType(ReactorMonitoring))
            .overview;
        expect(view.snapshot.capabilities.oxygenInstalled, isFalse);
        expect(
          view.evidence(ReadinessCriterion.oxygen),
          ReactorEvidence.notApplicable,
        );
        await tapVisible(
          tester,
          find.widgetWithText(OutlinedButton, s.controlMaintenance),
        );
        expect(find.byType(ControlMaintenance), findsOneWidget);
        expect(find.text(s.controlTitle), findsOneWidget);
        expect(find.text(s.controlMaintenance), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
    testWidgets('history summary and separated filters ($language)', (
      tester,
    ) async {
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: HistoryScreen(snapshot: SimulationEngine().snapshot),
            ),
          ),
          language,
        ),
      );
      final s = EcoLocalizations.of(tester.element(find.byType(HistoryScreen)));
      expect(find.text(s.historySummary), findsOneWidget);
      expect(find.text(s.historyEvidenceNote), findsOneWidget);
      final search = find.byKey(const ValueKey('history-search'));
      final filter = find.byKey(const ValueKey('history-filter'));
      expect(
        tester.getTopLeft(filter).dy - tester.getBottomLeft(search).dy,
        greaterThanOrEqualTo(12),
      );
      expect(tester.takeException(), isNull);
    });
  }
  test(
    'history projections isolate both sample windows without changing source',
    () {
      final snapshot = SimulationEngine().snapshot;
      final buffer = snapshot.batches.singleWhere((b) => b.id == '002');
      final projected = HistoryProjection(snapshot).batchSnapshot(buffer);
      expect(
        [
          ...projected.samples,
          ...projected.recentSamples,
        ].every((sample) => sample.batchId == buffer.id),
        isTrue,
      );
      expect(
        snapshot.samples.any((sample) => sample.batchId != buffer.id),
        isTrue,
      );
    },
  );
  test(
    'archived samples retain batch and lifecycle across discharge, reload and runs',
    () async {
      final preferences = MemoryDemoPreferences();
      final archive = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await archive.load();
      for (final run in ['first', 'second']) {
        final engine = SimulationEngine(
          simulatedDeviceId: 'one',
          scenario: SimulationScenario.verifiedDischarge,
        );
        for (var i = 0; i < 150; i++) {
          await archive.record(run, engine.snapshot);
          engine.advance();
        }
      }
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'one',
      );
      await restored.load();
      expect(restored.entries.map((entry) => entry['run']).toSet(), {
        'first',
        'second',
      });
      var discharged = 0;
      for (final entry in restored.entries) {
        final snapshot = archivedSnapshot(entry, 'one');
        final batch = snapshot.batches.single;
        final projection = HistoryProjection(snapshot);
        final start = projection
            .events(batch)
            .where((e) => e.reasonCode == 'processing')
            .firstOrNull;
        final discharge = projection
            .events(batch)
            .where((e) => e.kind == ProcessEventKind.discharge)
            .firstOrNull;
        final view = ReactorOverview(
          projection.batchSnapshot(batch),
          held: true,
        );
        for (final channel in view.channels) {
          for (final sample in view.history(channel)) {
            expect(sample.batchId, batch.id);
            expect(start, isNotNull);
            expect(sample.observedAt.isBefore(start!.startedAt), isFalse);
            if (discharge != null) {
              expect(sample.observedAt.isAfter(discharge.startedAt), isFalse);
            }
          }
        }
        if (batch.stage == BatchStage.discharged) {
          discharged++;
          expect(projection.duration(batch), const Duration(seconds: 36));
          expect(view.history(ReactorChannel.firstTemperature), isNotEmpty);
        }
      }
      expect(discharged, greaterThanOrEqualTo(2));
    },
  );
}
