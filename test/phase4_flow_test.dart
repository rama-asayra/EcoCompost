import 'package:ecocompost/app/eco_app.dart';
import 'package:ecocompost/data/mock/mock_auth_repository.dart';
import 'package:ecocompost/data/mock/mock_device_services.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/features/live_process/live_process.dart';
import 'package:ecocompost/features/onboarding/splash_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/memory_demo_preferences.dart';
import 'support/dashboard_test_app.dart';

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text).last;
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> enter(WidgetTester tester, String key, String value) async {
  final field = find.byKey(ValueKey(key));
  await tester.ensureVisible(field);
  await tester.enterText(field, value);
  await tester.pump();
}

Future<void> signInDemo(WidgetTester tester) async {
  await tapText(tester, 'Skip');
  await tapText(tester, 'Fill demo credentials');
  await tapText(tester, 'Sign in');
}

void main() {
  useReducedMotionForDashboardTests();
  testWidgets(
    'fresh app restores a device checkpoint and warns on active high temperature',
    (tester) async {
      final prefs = MemoryDemoPreferences();
      await tester.pumpWidget(EcoApp(preferences: prefs));
      await tester.pumpAndSettle();
      await signInDemo(tester);
      await tapText(tester, 'Add demo composter');
      expect(find.text('Simulated connection'), findsOneWidget);
      expect(find.text('Device connected'), findsNothing);
      await tapText(tester, 'Open dashboard');
      final first = tester
          .widget<Dashboard>(find.byType(Dashboard))
          .controller!;
      first.reset(SimulationScenario.highTemperature);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('High temperature'), findsWidgets);
      expect(find.textContaining('demo-demo'), findsOneWidget);
      expect(find.text('Demo composter'), findsOneWidget);
      first.setSpeed(4);
      first.setRunning(false);
      await tester.pumpAndSettle();
      final observed = first.snapshot.observedAt;
      final batchIds = first.snapshot.batches
          .map((record) => record.id)
          .toList();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(EcoApp(preferences: prefs));
      await tester.pumpAndSettle();
      expect(find.text('Last recorded simulation snapshot'), findsOneWidget);
      await tapText(tester, 'Open dashboard');
      final restored = tester
          .widget<Dashboard>(find.byType(Dashboard))
          .controller!;
      expect(restored, isNot(same(first)));
      expect(restored.scenario, SimulationScenario.highTemperature);
      expect(restored.speed, 4);
      expect(restored.running, isFalse);
      expect(restored.snapshot.batches.map((record) => record.id), batchIds);
      await tester.pump(const Duration(seconds: 3));
      expect(restored.snapshot.observedAt, observed);
      expect(find.text('Simulated telemetry live'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'onboarding, authentication validation, session restoration and logout guard the dashboard',
    (tester) async {
      final preferences = MemoryDemoPreferences();
      await tester.pumpWidget(EcoApp(preferences: preferences));
      expect(find.byType(SplashScreen), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byType(Dashboard), findsNothing);
      await tapText(tester, 'Next');
      expect(find.text('Monitor every stage'), findsOneWidget);
      await tapText(tester, 'Back');
      expect(find.text('Turn waste into growth.'), findsOneWidget);
      await tapText(tester, 'Next');
      await tapText(tester, 'Next');
      await tapText(tester, 'Get started');

      await tapText(tester, 'Sign in');
      expect(find.text('Enter a valid email address.'), findsOneWidget);
      await enter(tester, 'auth-email', 'bad@example.test');
      await enter(tester, 'auth-password', 'bad-password');
      await tapText(tester, 'Sign in');
      expect(find.text('The email or password is incorrect.'), findsOneWidget);

      await tapText(tester, 'Forgot password?');
      await enter(tester, 'auth-email', 'person@example.test');
      await tapText(tester, 'Preview reset request');
      expect(find.textContaining('No email was sent'), findsOneWidget);
      await tapText(tester, 'Sign in');

      await tapText(tester, 'Create account');
      await enter(tester, 'signup-name', 'Garden Keeper');
      await enter(tester, 'auth-email', 'garden@example.test');
      await enter(tester, 'auth-password', 'sample-pass');
      await enter(tester, 'auth-confirmation', 'other-pass');
      await tapText(tester, 'Create account');
      expect(find.text('The passwords must match.'), findsOneWidget);
      await enter(tester, 'auth-confirmation', 'sample-pass');
      await tapText(tester, 'Create account');
      expect(find.text('No devices yet'), findsOneWidget);
      expect(find.byType(Dashboard), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(EcoApp(preferences: preferences));
      await tester.pumpAndSettle();
      expect(find.text('No devices yet'), findsOneWidget);
      expect(find.textContaining('Garden Keeper'), findsOneWidget);
      await tapText(tester, 'Log out');
      expect(find.text('Sign in'), findsWidgets);
      expect(find.byType(Dashboard), findsNothing);
      expect(
        preferences.values.containsKey(MockAuthRepository.sessionKey),
        isFalse,
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(EcoApp(preferences: preferences));
      await tester.pumpAndSettle();
      expect(find.text('Sign in'), findsWidgets);
      expect(find.text('Get started'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'pairing validates discovery and Wi-Fi, then switches isolated dashboards',
    (tester) async {
      final devices = MockDeviceRepository(latency: Duration.zero);
      await tester.pumpWidget(
        EcoApp(
          preferences: MemoryDemoPreferences(),
          deviceRepository: devices,
          provisioning: const MockProvisioningService(latency: Duration.zero),
        ),
      );
      await tester.pumpAndSettle();
      await signInDemo(tester);
      await tapText(tester, 'Add demo composter');
      await tapText(tester, 'Add device');
      await enter(tester, 'pairing-code', 'invalid');
      await tapText(tester, 'Find device');
      expect(
        find.text('This demo device code was not recognized.'),
        findsOneWidget,
      );
      await tapText(tester, 'QR pairing preview');
      await tapText(tester, 'Use sample code');
      await tapText(tester, 'Retry');
      await enter(tester, 'pairing-name', 'Garden Unit');
      await tapText(tester, 'Confirm device and set up Wi-Fi');
      await tapText(tester, 'Enter network manually');
      await enter(
        tester,
        'wifi-manual-network',
        MockProvisioningService.demoNetwork,
      );
      await enter(tester, 'wifi-password', 'incorrect');
      await tapText(tester, 'Connect to simulated Wi-Fi');
      expect(
        find.text('The sample network password is incorrect.'),
        findsOneWidget,
      );
      await enter(
        tester,
        'wifi-password',
        MockProvisioningService.demoPassword,
      );
      await tapText(tester, 'Retry');
      expect(find.text('Device paired'), findsOneWidget);
      await tapText(tester, 'Back to My Devices');
      expect(devices.list('demo'), hasLength(2));

      await tapText(tester, 'Garden Unit');
      await tapText(tester, 'Open dashboard');
      final first = tester
          .widget<Dashboard>(find.byType(Dashboard))
          .controller!;
      first.reset(SimulationScenario.transferFailure);
      first.setRunning(false);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(NavigationDestination, 'Process'));
      await tester.pumpAndSettle();
      final firstProcess = tester
          .widget<LiveProcess>(find.byType(LiveProcess))
          .overview;
      expect(firstProcess.snapshot.deviceId, first.snapshot.deviceId);
      expect(firstProcess.stage(Subsystem.reactor).batchId, isNull);
      await tapText(tester, 'Profile');
      await tapText(tester, 'Switch device');
      await tapText(tester, 'Demo composter');
      await tapText(tester, 'Open dashboard');
      final second = tester
          .widget<Dashboard>(find.byType(Dashboard))
          .controller!;
      expect(second, isNot(same(first)));
      expect(second.snapshot.deviceId, isNot(first.snapshot.deviceId));
      expect(second.scenario, SimulationScenario.normal);
      await tester.tap(find.widgetWithText(NavigationDestination, 'Process'));
      await tester.pumpAndSettle();
      final secondProcess = tester
          .widget<LiveProcess>(find.byType(LiveProcess))
          .overview;
      expect(secondProcess.snapshot.deviceId, second.snapshot.deviceId);
      expect(secondProcess.stage(Subsystem.reactor).batchId, '001');
      await tapText(tester, 'Profile');
      await tapText(tester, 'Switch device');
      await tapText(tester, 'Garden Unit');
      await tapText(tester, 'Open dashboard');
      expect(
        tester.widget<Dashboard>(find.byType(Dashboard)).controller,
        same(first),
      );
      expect(first.scenario, SimulationScenario.transferFailure);
      await tapText(tester, 'Profile');
      await tapText(tester, 'Log out');
      expect(find.byType(Dashboard), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'onboarding and authentication fit 320 logical pixels at 2x in Arabic',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 680);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final preferences = MemoryDemoPreferences();
      await tester.pumpWidget(EcoApp(preferences: preferences));
      await tester.pumpAndSettle();
      await tapText(tester, 'العربية');
      expect(
        Directionality.of(tester.element(find.text('حوّل النفايات إلى نمو.'))),
        TextDirection.rtl,
      );
      await tapText(tester, 'تخطّي');
      expect(
        Directionality.of(
          tester.element(find.byKey(const ValueKey('auth-email'))),
        ),
        TextDirection.rtl,
      );
      tester.view.viewInsets = const FakeViewPadding(bottom: 260);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      await enter(tester, 'auth-email', 'arabic@example.test');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
