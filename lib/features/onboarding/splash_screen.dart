import 'package:flutter/material.dart';

import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return Scaffold(
      backgroundColor: EcoColors.forest,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(EcoSpace.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .9, end: 1),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 400),
                  curve: Curves.easeOut,
                  builder: (context, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: const CircleAvatar(
                    radius: 34,
                    backgroundColor: EcoColors.cream,
                    child: EcoBrandMark(),
                  ),
                ),
                const SizedBox(height: EcoSpace.md),
                Text(
                  s.appName,
                  textAlign: TextAlign.center,
                  style: EcoType.screenTitle.copyWith(color: EcoColors.surface),
                ),
                Text(
                  s.tagline,
                  textAlign: TextAlign.center,
                  style: EcoType.body.copyWith(color: EcoColors.cream),
                ),
                const SizedBox(height: EcoSpace.xl),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    s.initializingApp,
                    textAlign: TextAlign.center,
                    style: EcoType.body.copyWith(color: EcoColors.sage),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
