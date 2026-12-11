import 'package:ecocompost/core/design_system/components.dart';
import 'package:ecocompost/core/design_system/shell.dart';
import 'package:ecocompost/core/design_system/tokens.dart';
import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/features/design_showcase/design_showcase.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/dashboard_test_app.dart';

Widget host(Widget child, {String language = 'en', double scale = 1}) {
  final locale = Locale(language);
  return MaterialApp(
    locale: locale,
    supportedLocales: EcoLocalizations.supportedLocales,
    localizationsDelegates: EcoLocalizations.localizationsDelegates,
    theme: buildEcoTheme(locale: locale),
    builder: (context, content) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale)),
      child: content!,
    ),
    home: child,
  );
}

void resize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('progress follows RTL and requires a known fraction', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(
        const EcoScaffold(
          body: Column(
            children: [
              EcoProgressCard(
                title: 'تجهيز الدفعة',
                value: .6,
                valueLabel: '٦٠٪',
              ),
              EcoProgressCard(
                title: 'دفعة التخزين',
                value: null,
                valueLabel: 'غير متاح',
              ),
            ],
          ),
        ),
        language: 'ar',
      ),
    );

    final progress = find.byType(LinearProgressIndicator);
    expect(progress, findsOneWidget);
    expect(tester.widget<LinearProgressIndicator>(progress).minHeight, 9);
    expect(Directionality.of(tester.element(progress)), TextDirection.rtl);
  });

  testWidgets(
    'status conveys state through text, icon and one semantic label',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        host(
          const EcoScaffold(
            body: EcoStatusChip(
              status: EcoStatus.interlocked,
              label: 'Interlocked',
              semanticLabel: 'Transfer interlocked',
            ),
          ),
        ),
      );
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      expect(find.text('Interlocked'), findsOneWidget);
      expect(find.bySemanticsLabel('Transfer interlocked'), findsOneWidget);
      semantics.dispose();
    },
  );

  testWidgets('Arabic cards reflow at 320 pixels and double text scale', (
    tester,
  ) async {
    resize(tester, const Size(320, 700));
    await tester.pumpWidget(
      host(
        Builder(
          builder: (context) {
            final strings = EcoLocalizations.of(context);
            return EcoScaffold(
              body: EcoGrid(
                children: [
                  EcoSensorCard(
                    title: strings.temperatureProbe1,
                    value: '٤٨',
                    unit: strings.unitCelsius,
                  ),
                  EcoActuatorCard(
                    title: strings.ventilationFan,
                    requested: strings.labelValue(
                      strings.requestedState,
                      strings.on,
                    ),
                    confirmed: strings.labelValue(
                      strings.confirmedState,
                      strings.on,
                    ),
                    reasons: [strings.periodicAeration, strings.highAmmonia],
                  ),
                  EcoBatchCard(
                    title: strings.reactorBatch2,
                    identifier: strings.batchIdentifier('٠٠١'),
                  ),
                ],
              ),
            );
          },
        ),
        language: 'ar',
        scale: 2,
      ),
    );
    final sensor = find.byType(EcoSensorCard).first;
    final fan = find.byType(EcoActuatorCard);
    expect(Directionality.of(tester.element(sensor)), TextDirection.rtl);
    expect(
      Theme.of(tester.element(sensor)).textTheme.bodyMedium!.fontFamily,
      'Cairo',
    );
    expect(
      tester.getTopLeft(fan).dy,
      greaterThan(tester.getTopLeft(sensor).dy),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'narrow app navigation keeps all five destinations at large scale',
    (tester) async {
      resize(tester, const Size(320, 680));
      tester.platformDispatcher.textScaleFactorTestValue = 2.1;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(const DashboardTestApp());
      await tester.pump();
      expect(find.byType(NavigationDestination), findsNWidgets(5));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('showcase previews both locales and opens a detail sheet', (
    tester,
  ) async {
    resize(tester, const Size(390, 800));
    await tester.pumpWidget(host(const DesignShowcase()));
    final english = showcaseStrings(tester);
    expect(find.text(english.paletteTitle), findsOneWidget);
    expect(
      Theme.of(
        tester.element(find.byType(EcoScaffold)),
      ).textTheme.bodyMedium!.fontFamily,
      'Inter',
    );
    await tester.tap(find.text(english.switchToArabic));
    await tester.pump();
    final arabic = EcoLocalizations.of(
      tester.element(find.byType(EcoScaffold)),
    );
    expect(arabic.localeName, 'ar');
    expect(
      Directionality.of(tester.element(find.byType(EcoScaffold))),
      TextDirection.rtl,
    );

    final button = find.widgetWithText(EcoPrimaryButton, arabic.showcaseDetail);
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(EcoDetailSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

EcoLocalizations showcaseStrings(WidgetTester tester) =>
    EcoLocalizations.of(tester.element(find.byType(EcoScaffold)));
