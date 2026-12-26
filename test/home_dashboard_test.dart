import 'package:ecocompost/features/notifications/notification_center.dart';
import 'package:ecocompost/core/design_system/components.dart';
import 'package:ecocompost/core/design_system/tokens.dart';
import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/features/home/home_dashboard.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/dashboard_test_app.dart';

Widget host(SimulationController controller, {String language = 'en'}) {
  final locale = Locale(language);
  return MaterialApp(
    locale: locale,
    supportedLocales: EcoLocalizations.supportedLocales,
    localizationsDelegates: EcoLocalizations.localizationsDelegates,
    theme: buildEcoTheme(locale: locale),
    home: Dashboard(
      ar: language == 'ar',
      toggle: () {},
      controller: controller,
      deviceName: 'Farm Composter',
      deviceId: 'ECO-001',
      userName: 'Amal',
      onSwitchDevice: () {},
    ),
  );
}

Future<void> shortcut(WidgetTester tester, String title) async {
  final button = find.widgetWithText(OutlinedButton, title);
  await tester.ensureVisible(button);
  await tester.pump();
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  useReducedMotionForDashboardTests();
  testWidgets(
    'shared fan presents concurrent reasons and an unconfirmed command once',
    (tester) async {
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      controller.reset(SimulationScenario.highAmmonia);
      await tester.pumpWidget(host(controller));
      await tester.pumpAndSettle();
      final fan = find.widgetWithText(ListTile, 'Ventilation fan');
      expect(fan, findsOneWidget);
      expect(
        find.descendant(of: fan, matching: find.text('High ammonia')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fan, matching: find.text('Periodic aeration')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: fan, matching: find.text('Pending confirmation')),
        findsOneWidget,
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Home retains identity, sensor warnings, and correctly labeled paused readings',
    (tester) async {
      final controller = SimulationController(deviceId: 'ECO-001');
      addTearDown(controller.dispose);
      controller.reset(SimulationScenario.highTemperature);
      await tester.pumpWidget(host(controller));
      await tester.pumpAndSettle();
      expect(find.text('Farm Composter'), findsOneWidget);
      expect(find.textContaining('ECO-001'), findsOneWidget);
      expect(find.text('Welcome, Amal'), findsOneWidget);
      expect(find.text('Machine operating'), findsOneWidget);
      expect(find.text('#001'), findsOneWidget);
      expect(find.text('#002'), findsOneWidget);
      final temperature = find.widgetWithText(
        EcoSensorCard,
        'Temperature probe 1',
      );
      expect(
        tester.widget<EcoSensorCard>(temperature).status?.status,
        EcoStatus.warning,
      );
      final home = find.byType(HomeDashboard);
      expect(
        find.descendant(
          of: home,
          matching: find.widgetWithText(EcoSensorCard, 'O₂'),
        ),
        findsNothing,
      );
      expect(find.textContaining('Not installed'), findsOneWidget);
      final last = controller.snapshot.observedAt;
      controller.setRunning(false);
      await tester.pump(const Duration(seconds: 2));
      expect(controller.snapshot.observedAt, last);
      expect(find.text('Simulated telemetry live'), findsNothing);
      expect(find.text('Last recorded simulation snapshot'), findsWidgets);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Home shortcuts navigate to all three tabs and the notification center',
    (tester) async {
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      await tester.pumpWidget(host(controller));
      await tester.pumpAndSettle();
      final navigation = find.byType(NavigationBar);
      for (final (title, page) in [
        ('Live process', 1),
        ('Reactor monitoring', 2),
        ('Batch history', 3),
      ]) {
        await shortcut(tester, title);
        expect(tester.widget<NavigationBar>(navigation).selectedIndex, page);
        await tester.tap(find.widgetWithText(NavigationDestination, 'Home'));
        await tester.pumpAndSettle();
      }
      await shortcut(tester, 'Open notifications');
      expect(find.byType(NotificationCenter), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(tester.widget<NavigationBar>(navigation).selectedIndex, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Home remains usable at 320 pixels and 2x Arabic text', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 680);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final controller = SimulationController(active: false);
    addTearDown(controller.dispose);
    controller.reset(SimulationScenario.oxygenUnavailable);
    await tester.pumpWidget(host(controller, language: 'ar'));
    await tester.pumpAndSettle();
    final home = find.byType(HomeDashboard);
    final context = tester.element(home);
    final s = EcoLocalizations.of(context);
    expect(Directionality.of(context), TextDirection.rtl);
    final oxygen = find.widgetWithText(EcoSensorCard, s.oxygenSymbol);
    await tester.ensureVisible(oxygen);
    await tester.pump();
    expect(tester.widget<EcoSensorCard>(oxygen).value, isNull);
    expect(find.text(s.unavailableInstalled), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
