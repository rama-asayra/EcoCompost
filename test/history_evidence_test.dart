import 'package:ecocompost/data/simulation/batch_archive.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/dashboard/machine_presentation.dart';
import 'package:ecocompost/features/dashboard/simulation_labels.dart';
import 'package:ecocompost/features/history/history_screen.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'live_process_test.dart' show host;
import 'support/memory_demo_preferences.dart';

void main() {
  for (final locale in ['en', 'ar']) {
    testWidgets('archive details expose all stored evidence ($locale)', (
      tester,
    ) async {
      final at = DateTime.utc(2026, 1, 1, 8);
      final trigger = SensorSample(
        sensorId: 'moisture',
        kind: SensorKind.moisture,
        unit: SensorUnit.percent,
        observedAt: at,
        quality: SampleQuality.simulated,
        value: 40,
        batchId: '001',
      );
      final missing = SensorSample(
        sensorId: 'ammonia',
        kind: SensorKind.ammonia,
        unit: SensorUnit.partsPerMillion,
        observedAt: at,
        quality: SampleQuality.unavailable,
        batchId: '001',
      );
      final batch = BatchRecord(
        id: '001',
        stage: BatchStage.discharged,
        createdAt: at,
        updatedAt: at.add(const Duration(seconds: 40)),
        organicGrams: 600,
        sawdustTargetGrams: 120,
        sawdustGrams: 119,
        outputGrams: 650,
        maturity: MaturityStatus.verified,
      );
      final end = at.add(const Duration(seconds: 36));
      final confirmation = at.add(const Duration(seconds: 2));
      final snapshot = MachineSnapshot(
        deviceId: 'one',
        source: DataSource.simulated,
        observedAt: batch.updatedAt,
        batches: [batch],
        subsystems: {
          Subsystem.reactor: SubsystemState(
            subsystem: Subsystem.reactor,
            state: OperatingState.completed,
            updatedAt: end,
            batchId: batch.id,
          ),
        },
        readiness: {
          ReadinessCriterion.processingComplete: CriterionStatus.met,
          ReadinessCriterion.verificationEvidence: CriterionStatus.met,
        },
        recentSamples: [
          trigger,
          missing,
          SensorSample(
            sensorId: 'reactor-weight',
            kind: SensorKind.weight,
            unit: SensorUnit.grams,
            observedAt: at,
            quality: SampleQuality.simulated,
            value: 719,
            batchId: batch.id,
          ),
        ],
        events: [
          ProcessEvent(
            id: 'start',
            kind: ProcessEventKind.transition,
            subsystem: Subsystem.reactor,
            startedAt: at,
            batchId: batch.id,
            reasonCode: 'processing',
          ),
          ProcessEvent(
            id: 'end',
            kind: ProcessEventKind.transition,
            subsystem: Subsystem.reactor,
            startedAt: end,
            batchId: batch.id,
            reasonCode: 'processing_complete',
          ),
          ProcessEvent(
            id: 'action-with-evidence',
            kind: ProcessEventKind.automaticAction,
            subsystem: Subsystem.reactor,
            batchId: batch.id,
            startedAt: at,
            endedAt: end,
            reasonCode: 'low_moisture',
            trigger: trigger,
            threshold: 48,
            result: CommandStatus.executed,
            outputGrams: 650,
            actuator: ActuatorState(
              kind: ActuatorKind.waterPump,
              commanded: ActuatorPosition.on,
              commandedAt: at,
              confirmed: ActuatorPosition.on,
              confirmedAt: confirmation,
              demands: [
                ControlDemand(
                  ControlReason.lowMoisture,
                  reading: trigger,
                  threshold: 48,
                ),
              ],
            ),
          ),
        ],
        alerts: [
          MachineAlert(
            id: 'resolved-alert',
            severity: AlertSeverity.warning,
            code: 'sensor_unavailable',
            raisedAt: at,
            resolvedAt: end,
            subsystem: Subsystem.reactor,
            batchId: batch.id,
          ),
        ],
      );
      final archive = BatchArchive(
        MemoryDemoPreferences(),
        ownerId: 'owner',
        deviceId: 'one',
      );
      await archive.load();
      await archive.record('run', snapshot);
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: HistoryScreen(
                snapshot: snapshot,
                archive: archive,
                currentRunId: 'run',
              ),
            ),
          ),
          locale,
        ),
      );
      final s = EcoLocalizations.of(tester.element(find.byType(HistoryScreen)));
      final labels = MachinePresentation(s);
      final tile = find.byKey(
        const PageStorageKey<Object>(('history-expansion', ('one', 'run:001'))),
      );
      final header = find
          .descendant(of: tile, matching: find.byType(ListTile))
          .first;
      await tester.ensureVisible(header);
      await tester.pumpAndSettle();
      await tester.tap(header);
      await tester.pumpAndSettle();
      expect(find.text(s.batchRecords), findsOneWidget);
      expect(find.byKey(const ValueKey('history-search')), findsOneWidget);
      expect(
        find.text('${s.organicWeight}: ${labels.grams(600)}'),
        findsOneWidget,
      );
      expect(
        find.text(
          '${s.sawdustTargetActual}: ${labels.grams(120)} / ${labels.grams(119)}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          '${s.requestedState}: ${labels.position(ActuatorPosition.on)} · ${labels.clock(at)}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          '${s.confirmedState}: ${labels.position(ActuatorPosition.on)} · ${labels.clock(confirmation)}',
        ),
        findsOneWidget,
      );
      expect(
        find.text(commandLabel(CommandStatus.executed, s)),
        findsOneWidget,
      );
      expect(find.textContaining('action-with-evidence'), findsOneWidget);
      expect(
        find.textContaining('${s.reactorThreshold}: ${labels.number(48, 2)}'),
        findsNWidgets(2),
      );
      expect(find.textContaining('resolved-alert'), findsOneWidget);
      expect(find.textContaining(labels.clock(end)), findsWidgets);
      expect(find.text(s.reactorExternalEvidence), findsOneWidget);
      expect(
        find.textContaining(
          locale == 'en' ? 'criteria were not recorded' : 'لم تُسجل معايير',
        ),
        findsNothing,
      );
      final readings = find.byKey(
        const PageStorageKey<Object>(('history-readings', ('one', 'run:001'))),
      );
      final readingsHeader = find
          .descendant(of: readings, matching: find.byType(ListTile))
          .first;
      await tester.ensureVisible(readingsHeader);
      await tester.pumpAndSettle();
      await tester.tap(readingsHeader);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('ammonia · ${labels.clock(at)} · ${s.unavailable}'),
        findsOneWidget,
      );
      expect(
        find.textContaining('reactor-weight · ${labels.clock(at)}'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
