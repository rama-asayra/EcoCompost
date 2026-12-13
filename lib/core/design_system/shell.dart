import 'package:flutter/material.dart';
import 'tokens.dart';

class EcoBrandMark extends StatelessWidget {
  const EcoBrandMark({super.key});
  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: SizedBox.square(
      dimension: 38,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Icon(Icons.autorenew_rounded, size: 36, color: EcoColors.leaf),
          Icon(Icons.eco_rounded, size: 16, color: EcoColors.forest),
        ],
      ),
    ),
  );
}

class EcoAppBar extends StatelessWidget implements PreferredSizeWidget {
  const EcoAppBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.brand = false,
  });
  final String title;
  final List<Widget> actions;
  final bool brand;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) => AppBar(
    toolbarHeight: preferredSize.height,
    title: Row(
      children: [
        if (brand) ...[
          const EcoBrandMark(),
          const SizedBox(width: EcoSpace.xs),
        ],
        Flexible(
          child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ],
    ),
    actions: actions,
  );
}

class EcoScaffold extends StatelessWidget {
  const EcoScaffold({
    super.key,
    required this.body,
    this.appBar,
    this.navigation,
    this.scrollKey,
  });
  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? navigation;
  final Key? scrollKey;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: appBar,
    bottomNavigationBar: navigation,
    body: SafeArea(
      bottom: navigation == null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final padding = constraints.maxWidth >= 600
              ? EcoSpace.xl
              : EcoSpace.md;
          return ListView(
            key: scrollKey,
            padding: EdgeInsets.all(padding),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: EcoSpace.maxContent,
                  ),
                  child: SizedBox(width: double.infinity, child: body),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

class EcoBottomNavigation extends StatelessWidget {
  const EcoBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.destinations,
  });
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<NavigationDestination> destinations;
  @override
  Widget build(BuildContext context) => Material(
    color: EcoColors.surface,
    child: Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: EcoSpace.maxContent),
        child: NavigationBar(
          selectedIndex: selectedIndex,
          onDestinationSelected: onSelected,
          destinations: destinations,
          labelBehavior:
              MediaQuery.textScalerOf(context).scale(12) > 18 ||
                  MediaQuery.sizeOf(context).width < 340
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
        ),
      ),
    ),
  );
}

class EcoGrid extends StatelessWidget {
  const EcoGrid({
    super.key,
    required this.children,
    this.minWidth = 148,
    this.maxColumns = 4,
  });
  final List<Widget> children;
  final double minWidth;
  final int maxColumns;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaled = MediaQuery.textScalerOf(
        context,
      ).scale(minWidth).clamp(minWidth, minWidth * 1.6);
      final columns =
          ((constraints.maxWidth + EcoSpace.sm) / (scaled + EcoSpace.sm))
              .floor()
              .clamp(1, maxColumns);
      final width =
          (constraints.maxWidth - (columns - 1) * EcoSpace.sm) / columns;
      return Wrap(
        spacing: EcoSpace.sm,
        runSpacing: EcoSpace.sm,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
