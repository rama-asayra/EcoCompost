import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'home_dashboard_test.dart' show host;
import 'support/dashboard_test_app.dart';

void main() {
  useReducedMotionForDashboardTests();
  for (final locale in ['en', 'ar']) {
    for (final width in [320.0, 768.0, 1440.0]) {
      testWidgets(
        'simplified destinations at $width with large text ($locale)',
        (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 900);
          tester.platformDispatcher.textScaleFactorTestValue = 1.5;
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final controller = SimulationController(active: false);
          addTearDown(controller.dispose);
          await tester.pumpWidget(host(controller, language: locale));
          await tester.pumpAndSettle();
          final s = EcoLocalizations.of(tester.element(find.byType(Dashboard)));
          for (final label in [
            s.home,
            s.process,
            s.reactor,
            s.history,
            s.profile,
          ]) {
            await tester.tap(find.widgetWithText(NavigationDestination, label));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull, reason: label);
          }
          expect(find.text(s.showcaseTitle), findsNothing);
          expect(find.text(s.runSimulation), findsOneWidget);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  }
}
