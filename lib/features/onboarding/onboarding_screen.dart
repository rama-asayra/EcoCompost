import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/flow_art.dart';
import '../../core/design_system/flow_layout.dart';
import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.onComplete,
    required this.languageAction,
  });
  final Future<bool> Function() onComplete;
  final Widget languageAction;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _page = 0;
  bool _saving = false;
  bool _failed = false;

  Future<void> _finish() async {
    setState(() => _saving = true);
    final saved = await widget.onComplete();
    if (mounted) {
      setState(() {
        _saving = false;
        _failed = !saved;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final (title, detail) = [
      (s.tagline, s.onboardingGrowthDetail),
      (s.onboardingStages, s.onboardingStagesDetail),
      (s.onboardingAutomatic, s.onboardingAutomaticDetail),
    ][_page];

    return EcoFlowLayout(
      title: s.appName,
      actions: [widget.languageAction],
      footer: EcoFlowCard(
        children: [
          Semantics(
            label: s.onboardingSteps,
            value: MaterialLocalizations.of(context).formatDecimal(_page + 1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                3,
                (index) => AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: EcoSpace.xxs),
                  width: index == _page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: index == _page ? EcoColors.forest : EcoColors.sage,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),
          ),
          EcoPrimaryButton(
            label: _page == 2 ? s.getStarted : s.nextAction,
            onPressed: _saving
                ? null
                : _page == 2
                ? _finish
                : () => setState(() => _page++),
          ),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            children: [
              TextButton(
                onPressed: _saving || _page == 0
                    ? null
                    : () => setState(() => _page--),
                child: Text(s.backAction),
              ),
              TextButton(
                onPressed: _saving ? null : _finish,
                child: Text(s.skipAction),
              ),
            ],
          ),
        ],
      ),
      child: EcoFlowCard(
        children: [
          switch (_page) {
            0 => const EcoFlowArt(EcoScene.growth),
            1 => _MachineStory(s),
            _ => _ControlStory(s),
          },
          Text(title, style: EcoType.screenTitle),
          Text(detail, style: EcoType.body),
          if (_failed)
            EcoErrorState(title: s.errorTitle, message: s.storageUnavailable),
        ],
      ),
    );
  }
}

class _MachineStory extends StatelessWidget {
  const _MachineStory(this.s);
  final EcoLocalizations s;

  @override
  Widget build(BuildContext context) {
    final labels = [
      s.aiConveyor,
      s.cuttingPress,
      s.buffer,
      s.sawdustDosing,
      s.batchTransfer,
      s.reactor,
      s.output,
    ];
    final numbers = MaterialLocalizations.of(context);
    return Column(
      children: [
        const EcoFlowArt(EcoScene.composter),
        const SizedBox(height: EcoSpace.xs),
        Wrap(
          spacing: EcoSpace.xs,
          alignment: WrapAlignment.center,
          children: [
            for (final (index, label) in labels.indexed)
              Chip(
                label: Text('${numbers.formatDecimal(index + 1)} · $label'),
                backgroundColor: EcoColors.surface,
              ),
          ],
        ),
      ],
    );
  }
}

class _ControlStory extends StatelessWidget {
  const _ControlStory(this.s);
  final EcoLocalizations s;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: EcoColors.sage.withValues(alpha: .4),
      borderRadius: BorderRadius.circular(EcoSpace.radius),
    ),
    child: Padding(
      padding: const EdgeInsets.all(EcoSpace.md),
      child: Column(
        children: [
          Text(s.exampleOnly, style: EcoType.caption),
          for (final (icon, label) in [
            (Icons.water_drop_outlined, s.moistureExample),
            (Icons.settings_outlined, s.controllerExample),
            (Icons.water, s.sprayExample),
            (Icons.notifications_outlined, s.notifications),
          ])
            Padding(
              padding: const EdgeInsets.only(top: EcoSpace.xxs),
              child: Row(
                children: [
                  const SizedBox(width: EcoSpace.xs),
                  ExcludeSemantics(
                    child: CircleAvatar(
                      radius: 16,
                      backgroundColor: EcoColors.forest,
                      foregroundColor: EcoColors.surface,
                      child: Icon(icon, size: 17),
                    ),
                  ),
                  const SizedBox(width: EcoSpace.sm),
                  Expanded(child: Text(label, style: EcoType.card)),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
