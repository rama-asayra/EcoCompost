import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/theme.dart';
import '../features/dashboard/dashboard.dart';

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
    supportedLocales: const [Locale('en'), Locale('ar')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: buildEcoTheme(),
    home: Dashboard(ar: ar, toggle: () => setState(() => ar = !ar)),
  );
}
