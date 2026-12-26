import 'package:ecocompost/core/theme.dart';
import 'package:ecocompost/features/dashboard/dashboard.dart';
import 'package:ecocompost/l10n/eco_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// These functional suites use pumpAndSettle and exercise no animation timing.
void useReducedMotionForDashboardTests() {
  final platform =
      TestWidgetsFlutterBinding.ensureInitialized().platformDispatcher;
  setUp(
    () => platform.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true),
  );
  tearDown(platform.clearAccessibilityFeaturesTestValue);
}

/// Runs the original dashboard assertions independently of the gated entry.
class DashboardTestApp extends StatefulWidget {
  const DashboardTestApp({super.key});

  @override
  State<DashboardTestApp> createState() => _DashboardTestAppState();
}

class _DashboardTestAppState extends State<DashboardTestApp> {
  bool _ar = false;

  @override
  Widget build(BuildContext context) {
    final locale = Locale(_ar ? 'ar' : 'en');
    return MaterialApp(
      locale: locale,
      supportedLocales: EcoLocalizations.supportedLocales,
      localizationsDelegates: EcoLocalizations.localizationsDelegates,
      theme: buildEcoTheme(locale: locale),
      home: Dashboard(ar: _ar, toggle: () => setState(() => _ar = !_ar)),
    );
  }
}
