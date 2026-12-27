import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/data/simulation/notification_store.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/features/notifications/notification_center.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/history/history_batch_card.dart';
import 'support/memory_demo_preferences.dart';

Widget app(Widget home, {String language = 'en', double scale = 1}) =>
    MaterialApp(
      locale: Locale(language),
      supportedLocales: EcoLocalizations.supportedLocales,
      localizationsDelegates: EcoLocalizations.localizationsDelegates,
      theme: buildEcoTheme(locale: Locale(language)),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    );
void main() {
  for (final language in ['en', 'ar']) {
    testWidgets(
      'inbox filters, read actions, navigation and narrow large text $language',
      (tester) async {
        tester.view.physicalSize = const Size(320, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final store = NotificationStore(owner: 'u', device: 'd');
        await store.load();
        store.record(
          'r',
          MachineSnapshot(
            deviceId: 'd',
            source: DataSource.simulated,
            observedAt: DateTime.utc(2026),
            subsystems: const {},
            alerts: [
              MachineAlert(
                id: 'a',
                code: 'sensor_unavailable',
                severity: AlertSeverity.warning,
                raisedAt: DateTime.utc(2026),
                batchId: 'b',
                subsystem: Subsystem.reactor,
              ),
            ],
          ),
        );
        await store.save();
        RecordedNotification? opened;
        await tester.pumpWidget(
          app(
            NotificationCenter(store: store, onOpen: (n) => opened = n),
            language: language,
            scale: 2,
          ),
        );
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(NotificationCenter));
        final s = EcoLocalizations.of(context);
        expect(
          Directionality.of(context),
          language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        );
        expect(find.text(s.notificationUnread), findsOneWidget);
        await tester.tap(
          find.widgetWithText(FilterChip, s.notificationResolved),
        );
        await tester.pumpAndSettle();
        expect(find.text(s.noAlerts), findsOneWidget);
        await tester.tap(find.widgetWithText(FilterChip, s.notificationAll));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.byTooltip(s.notificationOpen),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.byTooltip(s.notificationOpen));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip(s.notificationOpen));
        await tester.pumpAndSettle();
        expect(opened?.batch, 'b');
        expect(opened?.stage, Subsystem.reactor);
        expect(store.unread, 0);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        store.dispose();
      },
    );
  }
  testWidgets('dashboard unread badge opens inbox and exact batch evidence', (
    tester,
  ) async {
    final controller = SimulationController(active: false);
    controller.reset(SimulationScenario.highTemperature);
    await tester.pumpWidget(
      app(Dashboard(ar: false, toggle: () {}, controller: controller)),
    );
    await tester.pumpAndSettle();
    controller.setActive(true);
    controller.setRunning(true);
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    controller.setRunning(false);
    await tester.pump();
    expect(controller.notifications.entries, isNotEmpty);
    final badge = tester.widget<Badge>(find.byType(Badge).first);
    expect(badge.isLabelVisible, true);
    final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
    await tester.tap(find.byTooltip(s.notifications));
    await tester.pumpAndSettle();
    final notification = controller.notifications.entries.firstWhere(
      (n) => n.run == controller.archiveRunId && n.batch != null,
    );
    final open = find.byKey(ValueKey('open-notification-${notification.id}'));
    await tester.scrollUntilVisible(
      open,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(open);
    await tester.pumpAndSettle();
    await tester.tap(open);
    await tester.pumpAndSettle();
    expect(find.byType(HistoryBatchCard), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
  });
  testWidgets(
    'historical notification keeps run identity after reset and opens archived evidence',
    (tester) async {
      final controller = SimulationController(
        active: false,
        archiveOwnerId: 'u',
        archivePreferences: MemoryDemoPreferences(),
      );
      await tester.pumpWidget(
        app(Dashboard(ar: false, toggle: () {}, controller: controller)),
      );
      await tester.pumpAndSettle();
      controller.reset(SimulationScenario.highTemperature);
      await tester.pumpAndSettle();
      controller.setActive(true);
      controller.setRunning(true);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      controller.setRunning(false);
      await tester.pumpAndSettle();
      final old = controller.notifications.entries.firstWhere(
        (n) => n.batch == '001',
      );
      controller.reset();
      await tester.pumpAndSettle();
      expect(controller.archiveRunId, isNot(old.run));
      final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
      await tester.tap(find.byTooltip(s.notifications));
      await tester.pumpAndSettle();
      final open = find.byKey(ValueKey('open-notification-${old.id}'));
      await tester.scrollUntilVisible(
        open,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(open);
      await tester.pumpAndSettle();
      await tester.tap(open);
      await tester.pumpAndSettle();
      final card = tester.widget<HistoryBatchCard>(
        find.byType(HistoryBatchCard),
      );
      expect(card.identity, (controller.snapshot.deviceId, old.run, old.batch));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
    },
  );
}
