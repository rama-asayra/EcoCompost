import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_repository.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/history/history_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'live_process_test.dart' show host;
import 'package:ecocompost/data/simulation/batch_archive.dart';
import 'support/memory_demo_preferences.dart';
import 'domain/batch_archive_test.dart' show FailingPreferences;
import 'package:ecocompost/features/dashboard/machine_presentation.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:ecocompost/features/reactor/reactor_trend.dart';

void main() {
  testWidgets(
    'archived current-run analytics use complete evidence once in both locales',
    (tester) async {
      final archive = BatchArchive(
        MemoryDemoPreferences(),
        ownerId: 'owner',
        deviceId: 'one',
      );
      final engine = SimulationEngine(
        simulatedDeviceId: 'one',
        scenario: SimulationScenario.verifiedDischarge,
      );
      await archive.load();
      for (var i = 0; i < 150; i++) {
        await archive.record('run', engine.snapshot);
        engine.advance();
      }
      final completed = archive.entries
          .map((e) => archivedSnapshot(e, 'one'))
          .where(
            (s) =>
                s.batches.single.stage == BatchStage.processed ||
                s.batches.single.stage == BatchStage.discharged,
          )
          .toList();
      final durations = completed
          .map((s) => HistoryProjection(s).duration(s.batches.single))
          .whereType<Duration>()
          .toList();
      final reductions = completed
          .map((s) => HistoryProjection(s).reduction(s.batches.single))
          .whereType<double>()
          .toList();
      expect(durations, isNotEmpty);
      expect(reductions, isNotEmpty);
      for (final locale in ['en', 'ar']) {
        await tester.pumpWidget(
          host(
            Scaffold(
              body: SingleChildScrollView(
                child: HistoryScreen(
                  key: ValueKey(locale),
                  snapshot: engine.snapshot,
                  archive: archive,
                  currentRunId: 'run',
                ),
              ),
            ),
            locale,
          ),
        );
        final context = tester.element(find.byType(HistoryScreen));
        final s = EcoLocalizations.of(context);
        final labels = MachinePresentation(s);
        final total = durations.reduce((a, b) => a + b);
        final title = locale == 'en'
            ? 'Total processing duration'
            : 'إجمالي مدة المعالجة';
        expect(
          find.text(
            '$title: ${labels.number(total.inSeconds.toDouble(), 0)} ${s.reactorSeconds} (${labels.number(durations.length.toDouble(), 0)})',
          ),
          findsOneWidget,
        );
        final massTitle = locale == 'en'
            ? 'Total mass reduction'
            : 'إجمالي انخفاض الكتلة';
        expect(
          find.text(
            '$massTitle: ${labels.grams(reductions.reduce((a, b) => a + b))} (${labels.number(reductions.length.toDouble(), 0)})',
          ),
          findsOneWidget,
        );
        final entry = archive.entries.firstWhere(
          (e) => (e['readiness'] as Map).isNotEmpty,
        );
        final tile = find.byKey(
          PageStorageKey<Object>(('history-expansion', ('one', entry['id']))),
        );
        final header = find
            .descendant(of: tile, matching: find.byType(ListTile))
            .first;
        await tester.ensureVisible(header);
        await tester.pumpAndSettle();
        if (find
            .descendant(of: tile, matching: find.byType(ReactorTrend))
            .evaluate()
            .isEmpty) {
          await tester.tap(header);
        }
        await tester.pumpAndSettle();
        expect(find.text(s.reactorExternalEvidence), findsOneWidget);
        expect(find.text('verificationEvidence'), findsNothing);
        expect(find.byType(HistoryScreen), findsOneWidget);
        expect(find.text(s.batchRecords), findsOneWidget);
        expect(find.byKey(const ValueKey('history-search')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'archive deletion supports cancel, failure and durable confirmation',
    (tester) async {
      final preferences = FailingPreferences();
      final archive = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: 'simulated-composter',
      );
      final engine = SimulationEngine(simulatedDeviceId: 'simulated-composter');
      await archive.load();
      await archive.record('run', engine.snapshot);
      final id = archive.entries.first['id'] as String;
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: HistoryScreen(
                snapshot: engine.snapshot,
                archive: archive,
                currentRunId: 'run',
              ),
            ),
          ),
          'en',
        ),
      );
      await tester.tap(
        find.byKey(
          PageStorageKey<Object>((
            'history-expansion',
            ('simulated-composter', id),
          )),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete archive').first);
      await tester.tap(find.text('Delete archive').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(archive.entries.any((e) => e['id'] == id), isTrue);
      preferences.failWrite = true;
      await tester.tap(find.text('Delete archive').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(archive.entries.any((e) => e['id'] == id), isTrue);
      preferences.failWrite = false;
      await tester.tap(find.text('Delete archive').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(
        find.byKey(
          PageStorageKey<Object>((
            'history-expansion',
            ('simulated-composter', id),
          )),
        ),
        findsNothing,
      );
      final restored = BatchArchive(
        preferences,
        ownerId: 'owner',
        deviceId: engine.snapshot.deviceId,
      );
      await restored.load();
      expect(restored.entries.any((e) => e['id'] == id), isFalse);
      expect(tester.takeException(), isNull);
    },
  );

  test(
    'current run archive retains evidence beyond checkpoint sample window',
    () async {
      final archive = BatchArchive(
        MemoryDemoPreferences(),
        ownerId: 'owner',
        deviceId: 'one',
      );
      final engine = SimulationEngine(simulatedDeviceId: 'one');
      await archive.load();
      for (var i = 0; i < 180; i++) {
        await archive.record('run', engine.snapshot);
        engine.advance();
      }
      final snapshots = archive.entries
          .map((e) => archivedSnapshot(e, 'one'))
          .toList();
      expect(
        snapshots.expand((s) => s.recentSamples).length,
        greaterThan(engine.snapshot.recentSamples.length),
      );
      expect(
        snapshots.any(
          (s) => HistoryProjection(s).duration(s.batches.single) != null,
        ),
        isTrue,
      );
    },
  );
  test(
    'recorded batch data survives checkpoint and remains device scoped',
    () async {
      final repository = SimulationRepository(deviceId: 'first');
      for (var i = 0; i < 15; i++) {
        repository.advance();
      }
      final checkpoint = repository.checkpoint();
      final restored = SimulationRepository(
        deviceId: 'first',
        checkpoint: checkpoint,
      );
      expect(restored.restored, isTrue);
      expect(
        restored.snapshot.recentSamples.length,
        repository.snapshot.recentSamples.length,
      );
      expect(() => restored.loadBatches('second'), throwsArgumentError);
      repository.dispose();
      restored.dispose();
    },
  );

  test('search, status and duration require recorded evidence', () {
    final engine = SimulationEngine(
      scenario: SimulationScenario.unverifiedMaturity,
    );
    for (var i = 0; i < 40; i++) {
      engine.advance();
    }
    final projection = HistoryProjection(engine.snapshot);
    final batch = projection.search('001', null).single;
    expect(projection.search('missing', null), isEmpty);
    expect(projection.search('001', BatchStage.collecting), isEmpty);
    expect(projection.duration(batch), isNotNull);
    expect(projection.reduction(batch), isNull);
  });

  testWidgets(
    'history filtering and details render in Arabic at narrow width',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 740);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: HistoryScreen(snapshot: SimulationEngine().snapshot),
            ),
          ),
          'ar',
        ),
      );
      expect(
        Directionality.of(tester.element(find.byType(HistoryScreen))),
        TextDirection.rtl,
      );
      await tester.enterText(
        find.byKey(const ValueKey('history-search')),
        'missing',
      );
      await tester.pump();
      expect(find.byType(ExpansionTile), findsNothing);
      await tester.enterText(
        find.byKey(const ValueKey('history-search')),
        '001',
      );
      await tester.pump();
      expect(
        find.byKey(
          const PageStorageKey<Object>((
            'history-expansion',
            (SimulationEngine.deviceId, 'live:001'),
          )),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
