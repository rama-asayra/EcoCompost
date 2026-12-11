import 'package:flutter/material.dart';
import 'design_system/tokens.dart';

const green = EcoColors.forest;

ThemeData buildEcoTheme({required Locale locale}) {
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: locale.languageCode == 'ar' ? 'Cairo' : 'Inter',
    fontFamilyFallback: const ['Inter', 'Cairo'],
    colorScheme: const ColorScheme.light(
      primary: EcoColors.forest,
      secondary: EcoColors.leaf,
      secondaryContainer: EcoColors.sage,
      onSecondaryContainer: EcoColors.ink,
      surface: EcoColors.surface,
      onSurface: EcoColors.ink,
      onSurfaceVariant: EcoColors.muted,
      outline: EcoColors.outline,
    ),
    scaffoldBackgroundColor: EcoColors.cream,
  );
  const corners = RoundedRectangleBorder(
    borderRadius: BorderRadius.all(Radius.circular(EcoSpace.radius)),
  );
  final text = base.textTheme;
  return base.copyWith(
    textTheme: text.copyWith(
      headlineSmall: text.headlineSmall!.merge(EcoType.screenTitle),
      titleLarge: text.titleLarge!.merge(EcoType.section),
      titleMedium: text.titleMedium!.merge(EcoType.card),
      bodyMedium: text.bodyMedium!.merge(EcoType.body),
      bodySmall: text.bodySmall!.merge(EcoType.caption),
      labelMedium: text.labelMedium!.merge(EcoType.status),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: EcoColors.cream,
      foregroundColor: EcoColors.ink,
      surfaceTintColor: Colors.transparent,
    ),
    inputDecorationTheme: const InputDecorationThemeData(
      filled: true,
      fillColor: EcoColors.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: EcoColors.muted),
      ),
      contentPadding: EdgeInsets.symmetric(
        horizontal: EcoSpace.md,
        vertical: EcoSpace.md,
      ),
    ),
    cardTheme: const CardThemeData(
      color: EcoColors.surface,
      elevation: 1,
      shadowColor: EcoColors.outline,
      surfaceTintColor: Colors.transparent,
      shape: corners,
      margin: EdgeInsets.only(bottom: EcoSpace.xs),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      indicatorColor: EcoColors.sage,
      backgroundColor: EcoColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: corners,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: corners,
      ),
    ),
  );
}
