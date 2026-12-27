import 'package:flutter/material.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../data/simulation/simulation_controller.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../home/home_dashboard.dart';
import '../home/home_overview.dart';
import 'twin_details.dart';
import 'twin_diagram.dart';
import 'twin_state.dart';

class DigitalTwinCard extends StatelessWidget {
  const DigitalTwinCard({
    super.key,
    required this.controller,
    required this.onNavigate,
  });
  final SimulationController controller;
  final ValueChanged<TwinDestination> onNavigate;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return EcoCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EcoSectionHeader(title: s.machineOverview),
          _TwinPanel(controller: controller, onNavigate: onNavigate),
          const SizedBox(height: EcoSpace.xs),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              icon: const Icon(Icons.open_in_full, size: 19),
              label: Text(s.twinExpand),
              onPressed: () async {
                final destination = await Navigator.of(context)
                    .push<TwinDestination>(
                      MaterialPageRoute(
                        builder: (_) =>
                            ExpandedDigitalTwin(controller: controller),
                      ),
                    );
                if (context.mounted && destination != null) {
                  onNavigate(destination);
                }
              },
            ),
          ),
        ],
      ),
    );
  }
}

class ExpandedDigitalTwin extends StatelessWidget {
  const ExpandedDigitalTwin({super.key, required this.controller});
  final SimulationController controller;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return EcoScaffold(
      appBar: EcoAppBar(title: s.twinTitle, brand: true),
      body: _TwinPanel(
        controller: controller,
        expanded: true,
        onNavigate: (destination) => Navigator.pop(context, destination),
      ),
    );
  }
}

class _TwinPanel extends StatefulWidget {
  const _TwinPanel({
    required this.controller,
    required this.onNavigate,
    this.expanded = false,
  });
  final SimulationController controller;
  final ValueChanged<TwinDestination> onNavigate;
  final bool expanded;

  @override
  State<_TwinPanel> createState() => _TwinPanelState();
}

class _TwinPanelState extends State<_TwinPanel> {
  TwinComponent? _selected;

  @override
  void didUpdateWidget(covariant _TwinPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) _selected = null;
  }

  Future<void> _select(TwinComponent part) async {
    setState(() => _selected = part);
    final destination = await showTwinDetails(context, widget.controller, part);
    if (mounted && destination != null) widget.onNavigate(destination);
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final snapshot = widget.controller.snapshot;
        final state = TwinState(snapshot, held: widget.controller.isHeld);
        final buffer = state.stage(TwinComponent.buffer)?.batchId;
        final reactor = state.stage(TwinComponent.reactor)?.batchId;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.expanded) ...[
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: telemetryChip(
                  HomeOverview(snapshot, held: state.held),
                  s,
                ),
              ),
              const SizedBox(height: EcoSpace.xs),
            ],
            LayoutBuilder(
              builder: (context, constraints) {
                final width = widget.expanded
                    ? constraints.maxWidth.clamp(0.0, 1280.0)
                    : constraints.maxWidth.clamp(0.0, 680.0);
                return Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: width,
                    child: InteractiveViewer(
                      minScale: 1,
                      maxScale: widget.expanded ? 4 : 1,
                      child: TwinDiagram(
                        key: ObjectKey(widget.controller),
                        state: state,
                        selected: _selected,
                        onSelect: _select,
                      ),
                    ),
                  ),
                );
              },
            ),
            if (widget.expanded) Text(s.twinPanHint, style: EcoType.caption),
            const SizedBox(height: EcoSpace.xs),
            Wrap(
              spacing: EcoSpace.sm,
              runSpacing: EcoSpace.xxs,
              children: [
                Text(
                  s.labelValue(s.bufferBatch, labels.batchId(buffer)),
                  style: EcoType.caption,
                ),
                Text(
                  s.labelValue(s.reactorBatch2, labels.batchId(reactor)),
                  style: EcoType.caption,
                ),
              ],
            ),
            if (_selected case final part?)
              Text(twinLabel(part, labels), style: EcoType.card),
            Text(s.twinFlowNote, style: EcoType.caption),
            if (widget.expanded) ...[
              const SizedBox(height: EcoSpace.lg),
              EcoSectionHeader(title: s.twinComponents),
              EcoGrid(
                minWidth: 280,
                maxColumns: 2,
                children: [
                  for (final part in TwinComponent.values)
                    OutlinedButton(
                      onPressed: () => _select(part),
                      child: Text(
                        '${MaterialLocalizations.of(context).formatDecimal(part.index + 1)} · ${twinLabel(part, labels)}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
