import 'package:ecocompost/core/design_system/shell.dart';
import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/data/simulation/simulation_engine.dart';
import 'package:ecocompost/features/machine_twin/digital_twin.dart';
import 'package:ecocompost/features/machine_twin/machine_painter.dart';
import 'package:ecocompost/features/machine_twin/twin_details.dart';
import 'package:ecocompost/features/machine_twin/twin_diagram.dart';
import 'package:ecocompost/features/machine_twin/twin_geometry.dart';
import 'package:ecocompost/features/machine_twin/twin_state.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Widget view, {String language = 'en'}) {
  final locale = Locale(language);
  return MaterialApp(
    locale: locale,
    supportedLocales: EcoLocalizations.supportedLocales,
    localizationsDelegates: EcoLocalizations.localizationsDelegates,
    theme: buildEcoTheme(locale: locale),
    home: view,
  );
}

MachinePainter painter(WidgetTester tester) =>
    tester
            .widget<CustomPaint>(
              find.byWidgetPredicate(
                (widget) =>
                    widget is CustomPaint && widget.painter is MachinePainter,
              ),
            )
            .painter!
        as MachinePainter;

void main() {
  testWidgets(
    'expanded route shares the same controller and returns the chosen destination',
    (tester) async {
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      TwinDestination? destination;
      await tester.pumpWidget(
        host(
          EcoScaffold(
            body: DigitalTwinCard(
              controller: controller,
              onNavigate: (value) => destination = value,
            ),
          ),
        ),
      );
      final expand = find.text('Expand digital twin');
      await tester.ensureVisible(expand);
      await tester.pump();
      await tester.tap(expand);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<ExpandedDigitalTwin>(find.byType(ExpandedDigitalTwin))
            .controller,
        same(controller),
      );
      await tester.tap(find.byKey(const ValueKey(TwinComponent.intake)));
      await tester.pumpAndSettle();
      final process = find.text('Open Process');
      await tester.ensureVisible(process);
      await tester.pump();
      await tester.tap(process);
      await tester.pumpAndSettle();
      expect(destination, TwinDestination.process);
      expect(find.byType(ExpandedDigitalTwin), findsNothing);
    },
  );

  testWidgets(
    'compact component opens consistent details and navigates to Reactor',
    (tester) async {
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      TwinDestination? destination;
      await tester.pumpWidget(
        host(
          EcoScaffold(
            body: DigitalTwinCard(
              controller: controller,
              onNavigate: (value) => destination = value,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey(TwinComponent.reactor)));
      await tester.pumpAndSettle();
      final details = tester.widget<TwinDetails>(find.byType(TwinDetails));
      expect(details.part, TwinComponent.reactor);
      expect(details.state.snapshot, same(controller.snapshot));
      expect(find.text('Temperature probe 1'), findsOneWidget);
      expect(find.text('Temperature probe 2'), findsOneWidget);
      expect(find.text('Not installed'), findsOneWidget);
      expect(find.text('#001'), findsOneWidget);
      expect(painter(tester).selected, TwinComponent.reactor);
      final button = find.text('Open Reactor');
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(destination, TwinDestination.reactor);
    },
  );

  testWidgets(
    'expanded Arabic view retains physical topology and supports 2x text',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 700);
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        host(ExpandedDigitalTwin(controller: controller), language: 'ar'),
      );
      await tester.pumpAndSettle();
      final diagram = find.byType(TwinDiagram);
      expect(Directionality.of(tester.element(diagram)), TextDirection.rtl);
      final intake = tester.getCenter(
        find.byKey(const ValueKey(TwinComponent.intake)),
      );
      final output = tester.getCenter(
        find.byKey(const ValueKey(TwinComponent.output)),
      );
      expect(intake.dx, lessThan(output.dx));
      final viewport = tester.getSize(diagram);
      expect(
        TwinGeometry.hitTest(
          TwinGeometry.place(const Offset(310, 245), viewport),
          viewport,
        ),
        TwinComponent.buffer,
      );
      final buttons = find.byType(OutlinedButton);
      expect(buttons, findsNWidgets(TwinComponent.values.length));
      expect(viewport.width, lessThanOrEqualTo(320));
      final canvas = tester.getRect(diagram);
      expect(canvas.left, greaterThanOrEqualTo(0));
      expect(canvas.right, lessThanOrEqualTo(320));
      final viewer = tester.widget<InteractiveViewer>(
        find.byType(InteractiveViewer),
      );
      expect(viewer.minScale, 1);
      expect(viewer.maxScale, 4);
      await tester.scrollUntilVisible(
        buttons.last,
        320,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      await tester.tap(buttons.last);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TwinDetails>(find.byType(TwinDetails)).part,
        TwinComponent.output,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'visual tickers animate only live evidence and dispose without advancing simulation',
    (tester) async {
      final engine = SimulationEngine()
        ..advance()
        ..advance();
      final snapshot = engine.snapshot;
      Widget view({required bool held}) => host(
        EcoScaffold(
          body: TwinDiagram(
            state: TwinState(snapshot, held: held),
            selected: null,
            onSelect: (_) {},
          ),
        ),
      );
      await tester.pumpWidget(view(held: false));
      await tester.pump(const Duration(milliseconds: 160));
      expect(painter(tester).motion.value, greaterThan(0));
      expect(engine.snapshot, same(snapshot));
      await tester.pumpWidget(view(held: true));
      await tester.pumpAndSettle();
      expect(painter(tester).motion.value, 0);
      await tester.pumpWidget(view(held: false));
      await tester.pump(const Duration(milliseconds: 120));
      expect(painter(tester).motion.value, greaterThan(0));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      expect(tester.binding.transientCallbackCount, 0);
      expect(tester.takeException(), isNull);
    },
  );
}
