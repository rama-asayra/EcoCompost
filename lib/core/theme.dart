import 'package:flutter/material.dart';

const green = Color(0xff174735);

ThemeData buildEcoTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: green),
  scaffoldBackgroundColor: const Color(0xfff3f6f1),
);
