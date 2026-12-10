import 'package:ecocompost/app/eco_app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows all five tabs and opens process stage details', (
    tester,
  ) async {
    await tester.pumpWidget(const EcoApp());

    expect(find.text('Machine overview'), findsOneWidget);
    for (final label in ['Home', 'Process', 'Reactor', 'History', 'Profile']) {
      expect(find.widgetWithText(NavigationDestination, label), findsOneWidget);
    }

    await tester.tap(find.widgetWithText(NavigationDestination, 'Process'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI & conveyor'));
    await tester.pumpAndSettle();

    expect(find.text('Organic (demo)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('switches to Arabic and applies RTL direction', (tester) async {
    await tester.pumpWidget(const EcoApp());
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
