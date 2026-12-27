import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:ecocompost/domain/machine_models.dart';
import 'package:ecocompost/data/simulation/simulation_controller.dart';
import 'package:ecocompost/features/control/control_maintenance.dart';
import 'package:ecocompost/data/simulation/simulation_scenario.dart';

Widget app(
  SimulationController controller,
  String language, {
  double scale = 1,
}) => MaterialApp(
  locale: Locale(language),
  supportedLocales: EcoLocalizations.supportedLocales,
  localizationsDelegates: EcoLocalizations.localizationsDelegates,
  theme: buildEcoTheme(locale: Locale(language)),
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: child!,
  ),
  home: Scaffold(
    body: ListenableBuilder(
      listenable: controller,
      builder: (context, _) =>
          ListView(children: [ControlMaintenance(controller: controller)]),
    ),
  ),
);

Future<void> ticks(WidgetTester tester, int count) async {
  for (var i = 0; i < count; i++) {
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> confirmButton(
  WidgetTester tester,
  Finder button,
  EcoLocalizations s,
) async {
  await tester.ensureVisible(button);
  await tester.pumpAndSettle();
  await tester.tap(button);
  await tester.pumpAndSettle();
  await tester.tap(find.text(s.confirmAction));
  await tester.pump();
}

void main() {
  for (final language in ['en', 'ar']) {
    testWidgets('confirmation, pending, execution and RTL $language', (
      tester,
    ) async {
      final controller = SimulationController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(controller, language));
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(ControlMaintenance));
      final s = EcoLocalizations.of(context);
      expect(
        Directionality.of(context),
        language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      );
      final manual = find.widgetWithText(ChoiceChip, s.controlManual);
      await tester.tap(manual);
      await tester.pumpAndSettle();
      expect(controller.commandResult, isNull);
      await tester.tap(find.text(s.cancelAction));
      await tester.pumpAndSettle();
      expect(controller.commandResult, isNull);
      await tester.tap(manual);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.confirmAction));
      await tester.pump();
      expect(controller.commandResult?.status, CommandStatus.requested);
      expect(find.textContaining(s.controlPending), findsOneWidget);
      expect(tester.widget<ChoiceChip>(manual).onSelected, isNull);
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(controller.commandResult?.status, CommandStatus.executed);
      expect(controller.snapshot.operatingMode, OperatingMode.manual);
      final on = find.byKey(const ValueKey('control-mixer'));
      await tester.ensureVisible(on);
      await tester.tap(on);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s.confirmAction));
      await tester.pump();
      expect(controller.commandResult?.status, CommandStatus.requested);
      expect(tester.widget<SwitchListTile>(on).value, isFalse);
      expect(tester.widget<SwitchListTile>(on).onChanged, isNull);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      expect(controller.commandResult?.status, CommandStatus.executed);
      controller.setRunning(false);
      await tester.pump();
      expect(tester.widget<SwitchListTile>(on).onChanged, isNull);
      expect(tester.takeException(), isNull);
      controller.setRunning(false);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'each actuator confirms On/Off and Automatic through UI $language',
      (tester) async {
        final controller = SimulationController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(app(controller, language));
        await tester.pumpAndSettle();
        final s = EcoLocalizations.of(
          tester.element(find.byType(ControlMaintenance)),
        );
        for (final kind in ActuatorKind.values) {
          controller.reset();
          await tester.pump();
          await confirmButton(
            tester,
            find.widgetWithText(ChoiceChip, s.controlManual),
            s,
          );
          await ticks(tester, 5);
          expect(controller.commandResult?.status, CommandStatus.executed);
          for (final position in [ActuatorPosition.on, ActuatorPosition.off]) {
            await confirmButton(
              tester,
              find.byKey(ValueKey('control-${kind.name}')),
              s,
            );
            expect(controller.controlCommand?.actuator, kind);
            expect(controller.controlCommand?.position, position);
            expect(controller.commandResult?.status, CommandStatus.requested);
            await ticks(tester, 5);
            expect(controller.commandResult?.status, CommandStatus.executed);
            expect(
              controller.snapshot.actuators
                  .singleWhere((a) => a.kind == kind)
                  .confirmed,
              position,
            );
          }
          await confirmButton(
            tester,
            find.widgetWithText(ChoiceChip, s.controlAutomatic),
            s,
          );
          await ticks(tester, 6);
          expect(controller.snapshot.operatingMode, OperatingMode.automatic);
          expect(controller.commandResult?.status, CommandStatus.executed);
        }
        expect(tester.takeException(), isNull);
        controller.setRunning(false);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'specific rejection is tied to command and clears at next dialog $language',
      (tester) async {
        final controller = SimulationController()
          ..reset(SimulationScenario.highTemperature);
        addTearDown(controller.dispose);
        await tester.pumpWidget(app(controller, language));
        await tester.pumpAndSettle();
        final s = EcoLocalizations.of(
          tester.element(find.byType(ControlMaintenance)),
        );
        await confirmButton(
          tester,
          find.widgetWithText(ChoiceChip, s.controlManual),
          s,
        );
        await ticks(tester, 5);
        await confirmButton(
          tester,
          find.byKey(const ValueKey('control-heater')),
          s,
        );
        await tester.pumpAndSettle();
        final error = tester
            .widget<Text>(find.byKey(const ValueKey('control-result')))
            .data!;
        expect(error, contains(s.heatingPads));
        expect(error, contains(s.on));
        expect(error, contains(s.rejected));
        expect(error, contains(s.controlTempLimit));
        expect(
          controller.snapshot.actuators
              .singleWhere((a) => a.kind == ActuatorKind.heater)
              .confirmed,
          ActuatorPosition.off,
        );
        final mixer = find.byKey(const ValueKey('control-mixer'));
        await tester.ensureVisible(mixer);
        await tester.pumpAndSettle();
        await tester.tap(mixer);
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('control-result')), findsNothing);
        expect(controller.commandResult, isNull);
        await tester.tap(find.text(s.confirmAction));
        await tester.pump();
        expect(controller.commandResult?.status, CommandStatus.requested);
        await ticks(tester, 5);
        expect(controller.commandResult?.status, CommandStatus.executed);
        final success = tester
            .widget<Text>(find.byKey(const ValueKey('control-result')))
            .data!;
        expect(success, contains(s.mixer));
        expect(success, contains(s.controlConfirmed));
        expect(success, isNot(contains(s.controlTempLimit)));
        controller.setRunning(false);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets(
      'completed processing explains disabled controls and can return Automatic $language',
      (tester) async {
        final controller = SimulationController();
        addTearDown(controller.dispose);
        await tester.pumpWidget(app(controller, language));
        await tester.pumpAndSettle();
        final s = EcoLocalizations.of(
          tester.element(find.byType(ControlMaintenance)),
        );
        await confirmButton(
          tester,
          find.widgetWithText(ChoiceChip, s.controlManual),
          s,
        );
        await ticks(tester, 40);
        expect(controller.snapshot.operatingMode, OperatingMode.manual);
        expect(find.text(s.controlProcessingEnded), findsOneWidget);
        for (final kind in ActuatorKind.values) {
          expect(
            tester
                .widget<SwitchListTile>(
                  find.byKey(ValueKey('control-${kind.name}')),
                )
                .onChanged,
            isNull,
          );
        }
        await confirmButton(
          tester,
          find.widgetWithText(ChoiceChip, s.controlAutomatic),
          s,
        );
        await ticks(tester, 5);
        expect(controller.snapshot.operatingMode, OperatingMode.automatic);
        expect(controller.commandResult?.status, CommandStatus.executed);
        controller.setRunning(false);
        await tester.pumpWidget(const SizedBox());
      },
    );

    testWidgets('narrow large text maintenance and controls $language', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = SimulationController(active: false);
      addTearDown(controller.dispose);
      await tester.pumpWidget(app(controller, language, scale: 2));
      await tester.pumpAndSettle();
      final s = EcoLocalizations.of(
        tester.element(find.byType(ControlMaintenance)),
      );
      await tester.ensureVisible(find.text(s.controlNoFaults));
      await tester.pumpAndSettle();
      expect(find.text(s.controlNoFaults), findsOneWidget);
      expect(tester.takeException(), isNull);
      controller.setRunning(false);
      await tester.pumpWidget(const SizedBox());
    });
  }
}
