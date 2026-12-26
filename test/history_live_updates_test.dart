import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/batch_archive.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/history/history_screen.dart';
import 'package:ecocompost/features/reactor/reactor_trend.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'live_process_test.dart' show host;
import 'support/memory_demo_preferences.dart';

void main() {
  testWidgets(
    'fallback hydration and same batch IDs in another run preserve record identity',
    (tester) async {
      final engine = SimulationEngine(simulatedDeviceId: 'one');
      final archive = BatchArchive(
        MemoryDemoPreferences(),
        ownerId: 'owner',
        deviceId: 'one',
      );
      final refresh = ValueNotifier<int>(0);
      addTearDown(refresh.dispose);
      await tester.pumpWidget(
        host(
          Scaffold(
            body: SingleChildScrollView(
              child: ValueListenableBuilder<int>(
                valueListenable: refresh,
                builder: (context, _, child) => HistoryScreen(
                  snapshot: engine.snapshot,
                  archive: archive,
                  currentRunId: 'run',
                ),
              ),
            ),
          ),
          'en',
        ),
      );
      final tile = find.byKey(
        const PageStorageKey<Object>(('history-expansion', ('one', 'run:001'))),
      );
      final header = find
          .descendant(of: tile, matching: find.byType(ListTile))
          .first;
      await tester.ensureVisible(header);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(header);
      await tester.pump(const Duration(milliseconds: 300));
      final state = tester.state(tile);
      final trend = find.descendant(
        of: tile,
        matching: find.byType(ReactorTrend),
      );
      final trendState = tester.state(trend);
      await archive.load();
      await archive.record('run', engine.snapshot);
      refresh.value++;
      await tester.pump();
      expect(tester.state(tile), same(state));
      expect(tester.state(trend), same(trendState));
      await archive.record('other-run', engine.snapshot);
      refresh.value++;
      await tester.pump();
      final other = find.byKey(
        const PageStorageKey<Object>((
          'history-expansion',
          ('one', 'other-run:001'),
        )),
      );
      expect(other, findsOneWidget);
      expect(
        find.descendant(of: other, matching: find.byType(ReactorTrend)),
        findsNothing,
      );
      expect(tester.state(tile), same(state));
      expect(find.byType(HistoryScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  for (final locale in ['en', 'ar']) {
    testWidgets(
      'expanded archives survive live completion, filters, deletion and navigation ($locale)',
      (tester) async {
        final controller = SimulationController(
          archivePreferences: MemoryDemoPreferences(),
          archiveOwnerId: 'owner',
          active: false,
        );
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          host(
            Dashboard(
              ar: locale == 'ar',
              toggle: () {},
              controller: controller,
            ),
            locale,
          ),
        );
        await tester.pump();
        controller.reset(SimulationScenario.verifiedDischarge);
        await tester.pump();
        final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
        await tester.tap(find.text(s.history).last);
        await tester.pumpAndSettle();
        final entry = controller.archive!.entries.lastWhere(
          (e) => e['run'] == controller.archiveRunId,
        );
        final tile = find.byKey(
          PageStorageKey<Object>((
            'history-expansion',
            (controller.snapshot.deviceId, entry['id']),
          )),
        );
        await tester.ensureVisible(tile);
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(of: tile, matching: find.byType(ListTile)).first,
        );
        await tester.pumpAndSettle();
        final tileState = tester.state(tile);
        expect(
          find.descendant(of: tile, matching: find.byType(ReactorTrend)),
          findsOneWidget,
        );
        expect(find.text(s.batchRecords), findsOneWidget);
        expect(find.byKey(const ValueKey('history-search')), findsOneWidget);
        controller.setActive(true);
        for (var i = 0; i < 65; i++) {
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull, reason: 'live step $i');
          expect(tester.state(tile), same(tileState));
        }
        final completed = SimulationArchiveCodec.readBatch(
          controller.archive!.entries.singleWhere(
            (e) => e['id'] == entry['id'],
          )['batch'],
        );
        expect(completed.stage, BatchStage.discharged);
        expect(
          find.descendant(of: tile, matching: find.byType(ReactorTrend)),
          findsOneWidget,
        );

        // Real dashboard scrolling and filtering must not share expansion storage.
        final search = find.byKey(const ValueKey('history-search'));
        await tester.ensureVisible(search);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.enterText(search, 'missing');
        await tester.pump();
        expect(tile, findsNothing);
        await tester.pump(const Duration(seconds: 1));
        await tester.enterText(search, '001');
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: tile, matching: find.byType(ReactorTrend)),
          findsOneWidget,
        );
        final filter = find.byType(DropdownButtonFormField<BatchStage?>);
        await tester.ensureVisible(filter);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(filter);
        await tester.pumpAndSettle();
        await tester.tap(find.text(s.collecting).last);
        await tester.pumpAndSettle();
        expect(tile, findsNothing);
        await tester.tap(filter);
        await tester.pumpAndSettle();
        await tester.tap(find.text(s.discharged).last);
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: tile, matching: find.byType(ReactorTrend)),
          findsOneWidget,
        );

        await tester.tap(find.text(s.home).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text(s.history).last);
        await tester.pumpAndSettle();
        expect(find.byType(HistoryScreen), findsOneWidget);
        expect(
          find.descendant(of: tile, matching: find.byType(ReactorTrend)),
          findsOneWidget,
        );
        final delete = find.descendant(
          of: tile,
          matching: find.byIcon(Icons.delete_outline),
        );
        await tester.ensureVisible(delete);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.tap(delete);
        await tester.pumpAndSettle();
        // The timer and archive writes continue while the confirmation route is up.
        await tester.pump(const Duration(seconds: 2));
        await tester.tap(
          find.widgetWithText(TextButton, locale == 'ar' ? 'حذف' : 'Delete'),
        );
        await tester.pumpAndSettle();
        expect(tile, findsNothing);
        await tester.pump(const Duration(seconds: 3));
        expect(tile, findsNothing);
        expect(
          controller.archive!.entries.any((e) => e['id'] == entry['id']),
          isFalse,
        );
        controller.setActive(false);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
