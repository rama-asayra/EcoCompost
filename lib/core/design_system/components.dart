import 'package:flutter/material.dart';
import 'tokens.dart';

class EcoCard extends StatelessWidget {
  const EcoCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(EcoSpace.md),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(padding: padding, child: child),
  );
}

class EcoPrimaryButton extends StatelessWidget {
  const EcoPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

class EcoSecondaryButton extends StatelessWidget {
  const EcoSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
  });
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onPressed,
    child: Text(label, textAlign: TextAlign.center),
  );
}

class EcoStatusChip extends StatelessWidget {
  const EcoStatusChip({
    super.key,
    required this.status,
    required this.label,
    this.semanticLabel,
  });
  final EcoStatus status;
  final String label;
  final String? semanticLabel;
  @override
  Widget build(BuildContext context) {
    final (icon, foreground, background) = status.style;
    return Semantics(
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: EcoSpace.xs,
            vertical: EcoSpace.xxs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: foreground),
              const SizedBox(width: EcoSpace.xxs),
              Flexible(
                child: Text(
                  label,
                  style: EcoType.status.copyWith(color: foreground),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class EcoSectionHeader extends StatelessWidget {
  const EcoSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });
  final String title;
  final String? subtitle;
  final Widget? action;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: EcoSpace.xs),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(header: true, child: Text(title, style: EcoType.section)),
        if (subtitle != null) Text(subtitle!, style: EcoType.body),
        if (action != null) action!,
      ],
    ),
  );
}

class _CardHeading extends StatelessWidget {
  const _CardHeading(this.icon, this.title);
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      ExcludeSemantics(
        child: CircleAvatar(
          radius: 14,
          backgroundColor: EcoColors.cream,
          foregroundColor: EcoColors.forest,
          child: Icon(icon, size: 18),
        ),
      ),
      const SizedBox(width: EcoSpace.xs),
      Flexible(child: Text(title, style: EcoType.card)),
    ],
  );
}

class EcoSensorCard extends StatelessWidget {
  const EcoSensorCard({
    super.key,
    required this.title,
    this.icon = Icons.sensors,
    this.value,
    this.unit,
    this.status,
    this.detail,
  });
  final String title;
  final String? value, unit, detail;
  final IconData icon;
  final EcoStatusChip? status;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CardHeading(icon, title),
        if (value != null) ...[
          const SizedBox(height: EcoSpace.xxs),
          Text.rich(
            TextSpan(
              text: value!,
              style: EcoType.value.copyWith(
                color: switch (status?.status) {
                  EcoStatus.warning => EcoStatus.warning.style.$2,
                  EcoStatus.fault => EcoStatus.fault.style.$2,
                  _ => null,
                },
              ),
              children: [
                if (unit != null) TextSpan(text: ' $unit', style: EcoType.unit),
              ],
            ),
          ),
        ],
        if (status != null) ...[const SizedBox(height: EcoSpace.xs), status!],
        if (detail != null) ...[
          const SizedBox(height: EcoSpace.xxs),
          Text(detail!, style: EcoType.caption),
        ],
      ],
    ),
  );
}

class EcoActuatorCard extends StatelessWidget {
  const EcoActuatorCard({
    super.key,
    required this.title,
    required this.requested,
    required this.confirmed,
    this.icon = Icons.settings_outlined,
    this.statuses = const [],
    this.reasons = const [],
  });
  final String title, requested, confirmed;
  final IconData icon;
  final List<EcoStatusChip> statuses;
  final List<String> reasons;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CardHeading(icon, title),
        const SizedBox(height: EcoSpace.xs),
        Text(requested, style: EcoType.caption),
        Text(confirmed, style: EcoType.card),
        if (statuses.isNotEmpty) ...[
          const SizedBox(height: EcoSpace.xs),
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xxs,
            children: statuses,
          ),
        ],
        if (reasons.isNotEmpty) const SizedBox(height: EcoSpace.xs),
        for (final reason in reasons) Text(reason, style: EcoType.caption),
      ],
    ),
  );
}

class EcoBatchCard extends StatelessWidget {
  const EcoBatchCard({
    super.key,
    required this.title,
    required this.identifier,
    this.status,
    this.detail,
  });
  final String title, identifier;
  final EcoStatusChip? status;
  final String? detail;
  @override
  Widget build(BuildContext context) => EcoSensorCard(
    title: title,
    icon: Icons.inventory_2_outlined,
    value: identifier,
    status: status,
    detail: detail,
  );
}

class EcoProgressCard extends StatelessWidget {
  const EcoProgressCard({
    super.key,
    required this.title,
    required this.value,
    required this.valueLabel,
    this.detail,
  });
  final String title, valueLabel;
  final double? value;
  final String? detail;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _CardHeading(Icons.track_changes, title),
        const SizedBox(height: EcoSpace.xs),
        if (value != null)
          LinearProgressIndicator(
            minHeight: 9,
            borderRadius: BorderRadius.circular(EcoSpace.xs),
            value: value,
            semanticsLabel: title,
            semanticsValue: valueLabel,
          ),
        const SizedBox(height: EcoSpace.xs),
        Text(valueLabel, style: EcoType.card),
        if (detail != null) Text(detail!, style: EcoType.caption),
      ],
    ),
  );
}

class EcoAlertCard extends StatelessWidget {
  const EcoAlertCard({
    super.key,
    required this.title,
    this.message,
    this.timestamp,
    required this.status,
  });
  final String title;
  final String? message, timestamp;
  final EcoStatusChip status;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: EcoType.card),
        const SizedBox(height: EcoSpace.xxs),
        if (message != null) Text(message!),
        const SizedBox(height: EcoSpace.xs),
        status,
        if (timestamp != null) ...[
          const SizedBox(height: EcoSpace.xxs),
          Text(timestamp!, style: EcoType.caption),
        ],
      ],
    ),
  );
}

class EcoConnectionBanner extends StatelessWidget {
  const EcoConnectionBanner({
    super.key,
    required this.title,
    required this.status,
    this.timestamp,
  });
  final String title;
  final EcoStatusChip status;
  final String? timestamp;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: EcoType.card),
        const SizedBox(height: EcoSpace.xs),
        status,
        if (timestamp != null) ...[
          const SizedBox(height: EcoSpace.xxs),
          Text(timestamp!, style: EcoType.caption),
        ],
      ],
    ),
  );
}

class EcoEmptyState extends StatelessWidget {
  const EcoEmptyState({
    super.key,
    required this.title,
    this.message,
    this.action,
  });
  final String title;
  final String? message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => _EcoFeedback(
    icon: Icons.inbox_outlined,
    title: title,
    message: message,
    action: action,
  );
}

class EcoLoadingState extends StatelessWidget {
  const EcoLoadingState({super.key, required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Semantics(
      label: label,
      liveRegion: true,
      excludeSemantics: true,
      child: Row(
        children: [
          const SizedBox.square(
            dimension: EcoSpace.xl,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          const SizedBox(width: EcoSpace.sm),
          Expanded(child: Text(label)),
        ],
      ),
    ),
  );
}

class EcoErrorState extends StatelessWidget {
  const EcoErrorState({
    super.key,
    required this.title,
    required this.message,
    this.action,
  });
  final String title, message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => _EcoFeedback(
    icon: Icons.error_outline,
    title: title,
    message: message,
    action: action,
  );
}

class _EcoFeedback extends StatelessWidget {
  const _EcoFeedback({
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CardHeading(icon, title),
        if (message != null) ...[
          const SizedBox(height: EcoSpace.xs),
          Text(message!, style: EcoType.caption),
        ],
        if (action != null) ...[const SizedBox(height: EcoSpace.xs), action!],
      ],
    ),
  );
}

class EcoDetailSheet extends StatelessWidget {
  const EcoDetailSheet({super.key, required this.title, required this.child});
  final String title;
  final Widget child;
  static Future<T?> show<T>(BuildContext context, WidgetBuilder builder) =>
      showModalBottomSheet<T>(
        context: context,
        builder: builder,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        constraints: const BoxConstraints(maxWidth: 640),
      );
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        EcoSpace.xl,
        0,
        EcoSpace.xl,
        EcoSpace.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EcoSectionHeader(title: title),
          child,
        ],
      ),
    ),
  );
}

class EcoChartContainer extends StatelessWidget {
  const EcoChartContainer({
    super.key,
    this.title,
    required this.child,
    this.controls,
  });
  final String? title;
  final Widget child;
  final Widget? controls;
  @override
  Widget build(BuildContext context) => EcoCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) EcoSectionHeader(title: title!),
        if (controls != null) controls!,
        child,
      ],
    ),
  );
}

class EcoConfirmationDialog extends StatelessWidget {
  const EcoConfirmationDialog({
    super.key,
    required this.title,
    required this.message,
    required this.cancelLabel,
    required this.confirmLabel,
  });
  final String title, message, cancelLabel, confirmLabel;
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(title),
    content: Text(message),
    actions: [
      EcoSecondaryButton(
        label: cancelLabel,
        onPressed: () => Navigator.pop(context, false),
      ),
      EcoPrimaryButton(
        label: confirmLabel,
        onPressed: () => Navigator.pop(context, true),
      ),
    ],
  );
}
