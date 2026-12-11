import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/dashboard_test_app.dart';

void main() {
  testWidgets('oxygen chart and readout follow the installed capability', (
    tester,
  ) async {
    await tester.pumpWidget(const DashboardTestApp());
    final reactor = find.widgetWithText(NavigationDestination, 'Reactor');
    await tester.tap(reactor);
    await tester.pumpAndSettle();

    Iterable<String?> chartOptions() => tester
        .widget<DropdownButton<String>>(
          find.byWidgetPredicate((widget) => widget is DropdownButton<String>),
        )
        .items!
        .map((item) => item.value);

    expect(find.text('Not installed'), findsOneWidget);
    expect(chartOptions(), isNot(contains('oxygen')));

    await tester.tap(find.widgetWithText(NavigationDestination, 'Profile'));
    await tester.pumpAndSettle();
    tester
        .widget<DropdownButton<SimulationScenario>>(
          find.byWidgetPredicate(
            (widget) => widget is DropdownButton<SimulationScenario>,
          ),
        )
        .onChanged!(SimulationScenario.oxygenUnavailable);
    await tester.pumpAndSettle();
    await tester.tap(reactor);
    await tester.pumpAndSettle();

    expect(find.text('Unavailable (installed)'), findsOneWidget);
    expect(chartOptions(), contains('oxygen'));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Home, Process and an open detail follow the same simulation', (
    tester,
  ) async {
    final expected = SimulationEngine()..advance();
    await tester.pumpWidget(const DashboardTestApp());
    await tester.pump(const Duration(seconds: 1));

    final temperature = expected.snapshot.samples.first.value!;
    expect(find.text('${temperature.toStringAsFixed(1)} °C'), findsOneWidget);
    expect(find.text('#001'), findsOneWidget);
    expect(find.text('#002'), findsOneWidget);

    await tester.tap(find.widgetWithText(NavigationDestination, 'Process'));
    await tester.pump();
    expect(find.text('Capturing waste image'), findsOneWidget);
    await tester.tap(find.text('AI & conveyor'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Capturing waste image'), findsWidgets);
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('Organic (demo)'), findsWidgets);
    expect(find.text('Organic'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('shows all five tabs and opens process stage details', (
    tester,
  ) async {
    await tester.pumpWidget(const DashboardTestApp());

    expect(find.text('Machine overview'), findsOneWidget);
    for (final label in ['Home', 'Process', 'Reactor', 'History', 'Profile']) {
      expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
    }

    await tester.tap(find.widgetWithText(NavigationDestination, 'Process'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI & conveyor'));
    await tester.pumpAndSettle();

    expect(find.text('Batch'), findsOneWidget);
    expect(find.text('Updated'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('switches to Arabic and applies RTL direction', (tester) async {
    await tester.pumpWidget(const DashboardTestApp());
    await tester.tap(find.widgetWithText(NavigationDestination, 'Profile'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    final navigation = find.byType(NavigationBar);
    expect(Directionality.of(tester.element(navigation)), TextDirection.rtl);
    expect(find.text('الحساب'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
