import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/design_system/tokens.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import 'machine_painter.dart';
import 'twin_details.dart';
import 'twin_geometry.dart';
import 'twin_state.dart';

class TwinDiagram extends StatefulWidget {
  const TwinDiagram({
    super.key,
    required this.state,
    required this.selected,
    required this.onSelect,
  });
  final TwinState state;
  final TwinComponent? selected;
  final ValueChanged<TwinComponent> onSelect;

  @override
  State<TwinDiagram> createState() => _TwinDiagramState();
}

class _TwinDiagramState extends State<TwinDiagram>
    with TickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1050),
  );
  late final _material = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
    value: 1,
  );
  Set<TwinComponent> _pulses = const {};

  bool get _canAnimate =>
      widget.state.live &&
      TickerMode.of(context) &&
      !MediaQuery.disableAnimationsOf(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant TwinDiagram oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
    final previous = oldWidget.state;
    final current = widget.state;
    if (!_canAnimate ||
        previous.snapshot.deviceId != current.snapshot.deviceId ||
        !previous.live) {
      _pulses = const {};
      _material.value = 1;
      return;
    }
    final next = {
      for (final part in [TwinComponent.transfer, TwinComponent.output])
        if (current.confirmation(part) case final event?
            when event.id != previous.confirmation(part)?.id)
          part,
    };
    if (next.isNotEmpty) {
      _pulses = next;
      _material.forward(from: 0);
    }
  }

  void _syncMotion() {
    if (_canAnimate && TwinComponent.values.any(widget.state.moving)) {
      if (!_motion.isAnimating) _motion.repeat();
    } else {
      _motion.stop();
      _motion.value = 0;
    }
    if (!_canAnimate) {
      _material.value = 1;
      _pulses = const {};
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _material.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    return Semantics(
      container: true,
      label: s.twinGeometryLabel,
      explicitChildNodes: true,
      child: AspectRatio(
        aspectRatio: TwinGeometry.size.aspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final viewport = constraints.biggest;
            final hitSize = viewport.width < 460 ? 32.0 : 44.0;
            return Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    key: const ValueKey('twin-canvas'),
                    excludeFromSemantics: true,
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (event) {
                      if (TwinGeometry.hitTest(event.localPosition, viewport)
                          case final part?) {
                        widget.onSelect(part);
                      }
                    },
                    child: _drawing(),
                  ),
                ),
                for (final part in TwinComponent.values)
                  _pin(
                    context,
                    part,
                    labels,
                    TwinGeometry.place(TwinGeometry.pins[part]!, viewport),
                    hitSize,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _drawing() {
    final state = widget.state;
    final fill = state.bufferFill;
    Widget paint(double? value) => RepaintBoundary(
      child: CustomPaint(
        painter: MachinePainter(
          state: state,
          selected: widget.selected,
          motion: _motion,
          materialPulse: _material,
          confirmedMaterial: _pulses,
          fill: value,
        ),
        child: const SizedBox.expand(),
      ),
    );
    if (!_canAnimate || fill == null) return paint(fill);
    return TweenAnimationBuilder<double>(
      key: ValueKey(state.stage(TwinComponent.buffer)?.batchId),
      tween: Tween(end: fill),
      duration: const Duration(milliseconds: 280),
      builder: (context, value, _) => paint(value),
    );
  }

  Widget _pin(
    BuildContext context,
    TwinComponent part,
    MachinePresentation labels,
    Offset point,
    double hitSize,
  ) {
    final selected = part == widget.selected;
    final active = widget.state.moving(part);
    final name = twinLabel(part, labels);
    return Positioned(
      left: point.dx - hitSize / 2,
      top: point.dy - hitSize / 2,
      width: hitSize,
      height: hitSize,
      child: Semantics(
        sortKey: OrdinalSortKey(part.index.toDouble()),
        button: true,
        selected: selected,
        label: name,
        child: Tooltip(
          message: name,
          excludeFromSemantics: true,
          child: Material(
            type: MaterialType.transparency,
            child: InkResponse(
              key: ValueKey(part),
              radius: hitSize / 2,
              onTap: () => widget.onSelect(part),
              child: Center(
                child: Container(
                  width: hitSize < 40 ? 23 : 28,
                  height: hitSize < 40 ? 23 : 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? EcoColors.forest
                        : active
                        ? EcoColors.sage
                        : EcoColors.surface,
                    border: Border.all(
                      color: selected ? EcoColors.surface : EcoColors.forest,
                      width: selected ? 2.5 : 1.4,
                    ),
                  ),
                  child: ExcludeSemantics(
                    child: Text(
                      MaterialLocalizations.of(
                        context,
                      ).formatDecimal(part.index + 1),
                      textScaler: TextScaler.noScaling,
                      style: EcoType.caption.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: selected ? EcoColors.surface : EcoColors.forest,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
