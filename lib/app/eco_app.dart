import 'package:flutter/material.dart';

import '../core/theme.dart';
import '../features/dashboard/dashboard.dart';
import '../l10n/eco_localizations.dart';

class EcoApp extends StatefulWidget {
  const EcoApp({super.key});
  @override
  State<EcoApp> createState() => _EcoAppState();
}

class _EcoAppState extends State<EcoApp> {
  bool ar = false;
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    locale: Locale(ar ? 'ar' : 'en'),
    supportedLocales: EcoLocalizations.supportedLocales,
    localizationsDelegates: EcoLocalizations.localizationsDelegates,
    onGenerateTitle: (context) => EcoLocalizations.of(context).appName,
    theme: buildEcoTheme(locale: Locale(ar ? 'ar' : 'en')),
    home: Dashboard(ar: ar, toggle: () => setState(() => ar = !ar)),
  );
}
