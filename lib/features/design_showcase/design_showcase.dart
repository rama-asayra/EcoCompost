import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/design_system/components.dart';
import '../../core/design_system/shell.dart';
import '../../core/design_system/tokens.dart';
import '../../core/theme.dart';
import '../../l10n/eco_localizations.dart';

class DesignShowcase extends StatefulWidget {
  const DesignShowcase({super.key});

  @override
  State<DesignShowcase> createState() => _DesignShowcaseState();
}

class _DesignShowcaseState extends State<DesignShowcase> {
  Locale? _previewLocale;

  @override
  Widget build(BuildContext context) {
    final locale = _previewLocale ?? Localizations.localeOf(context);
    return Localizations.override(
      context: context,
      locale: locale,
      child: Theme(
        data: buildEcoTheme(locale: locale),
        child: Builder(
          builder: (context) {
            final strings = EcoLocalizations.of(context);
            return _content(context, strings, locale);
          },
        ),
      ),
    );
  }

  Widget _content(
    BuildContext context,
    EcoLocalizations strings,
    Locale locale,
  ) {
    final rtl = locale.languageCode == 'ar';
    final number = NumberFormat.decimalPattern(strings.localeName);
    final batchNumber = NumberFormat('000', strings.localeName);
    final previewTime = DateFormat.yMMMd(
      strings.localeName,
    ).add_jms().format(DateTime.utc(2026, 1, 1, 12).toLocal());
    const collectedGrams = 360;
    const targetGrams = 600;
    final preparation = collectedGrams / targetGrams;
    EcoStatusChip chip(EcoStatus status, String label) =>
        EcoStatusChip(status: status, label: label);

    final palette = [
      (strings.paletteForest, EcoColors.forest),
      (strings.paletteLeaf, EcoColors.leaf),
      (strings.paletteSage, EcoColors.sage),
      (strings.paletteCream, EcoColors.cream),
      (strings.paletteEarth, EcoColors.earth),
      (strings.paletteSurface, EcoColors.surface),
      (strings.paletteInk, EcoColors.ink),
      (strings.paletteMuted, EcoColors.muted),
    ];

    void previewDetails() => EcoDetailSheet.show<void>(
      context,
      (_) => Localizations.override(
        context: context,
        locale: locale,
        child: Theme(
          data: buildEcoTheme(locale: locale),
          child: EcoDetailSheet(
            title: strings.reactorBatch2,
            child: EcoBatchCard(
              title: strings.reactorBatch2,
              identifier: strings.batchIdentifier(batchNumber.format(1)),
              status: chip(EcoStatus.active, strings.processing),
              detail: strings.oxygenNotMeasured,
            ),
          ),
        ),
      ),
    );

    void previewDialog() => showDialog<bool>(
      context: context,
      builder: (_) => Localizations.override(
        context: context,
        locale: locale,
        child: Theme(
          data: buildEcoTheme(locale: locale),
          child: EcoConfirmationDialog(
            title: strings.showcaseConfirmation,
            message: strings.confirmMessage,
            cancelLabel: strings.cancelAction,
            confirmLabel: strings.confirmAction,
          ),
        ),
      ),
    );

    return EcoScaffold(
      appBar: EcoAppBar(
        title: strings.showcaseTitle,
        actions: [
          TextButton(
            onPressed: () =>
                setState(() => _previewLocale = Locale(rtl ? 'en' : 'ar')),
            child: Text(rtl ? strings.switchToEnglish : strings.switchToArabic),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EcoSectionHeader(title: strings.paletteTitle),
          EcoGrid(
            minWidth: 130,
            children: [
              for (final (label, color) in palette)
                EcoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          border: Border.all(color: EcoColors.outline),
                          borderRadius: BorderRadius.circular(EcoSpace.xs),
                        ),
                        child: const SizedBox(
                          height: EcoSpace.xxl,
                          width: double.infinity,
                        ),
                      ),
                      const SizedBox(height: EcoSpace.xs),
                      Text(label, style: EcoType.caption),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: EcoSpace.lg),
          EcoSectionHeader(title: strings.typographyTitle),
          EcoCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(strings.appName, style: EcoType.screenTitle),
                Text(strings.machineOverview, style: EcoType.section),
                Text(strings.temperatureProbe1, style: EcoType.card),
                Wrap(
                  spacing: EcoSpace.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(number.format(48), style: EcoType.value),
                    Text(strings.unitCelsius, style: EcoType.unit),
                  ],
                ),
                Text(strings.tagline, style: EcoType.body),
                Text(strings.simulatedReading, style: EcoType.caption),
                Text(strings.processing, style: EcoType.status),
              ],
            ),
          ),
          EcoSectionHeader(title: strings.buttonsTitle),
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xs,
            children: [
              EcoPrimaryButton(
                label: strings.showcaseDetail,
                onPressed: previewDetails,
              ),
              EcoSecondaryButton(
                label: strings.showcaseConfirmation,
                onPressed: previewDialog,
              ),
            ],
          ),
          const SizedBox(height: EcoSpace.lg),
          EcoSectionHeader(title: strings.statesTitle),
          Wrap(
            spacing: EcoSpace.xs,
            runSpacing: EcoSpace.xs,
            children: [
              chip(EcoStatus.active, strings.active),
              chip(EcoStatus.completed, strings.completedStatus),
              chip(EcoStatus.waiting, strings.waitingStatus),
              chip(EcoStatus.idle, strings.idle),
              chip(EcoStatus.warning, strings.warningStatus),
              chip(EcoStatus.fault, strings.faultStatus),
              chip(EcoStatus.disconnected, strings.deviceDisconnected),
              chip(EcoStatus.interlocked, strings.interlocked),
              chip(EcoStatus.unavailable, strings.unavailable),
              chip(EcoStatus.notInstalled, strings.notInstalled),
            ],
          ),
          const SizedBox(height: EcoSpace.lg),
          EcoSectionHeader(title: strings.cardsTitle),
          EcoGrid(
            maxColumns: 2,
            children: [
              EcoSensorCard(
                title: strings.temperatureProbe1,
                icon: Icons.device_thermostat,
                value: number.format(48),
                unit: strings.unitCelsius,
                status: chip(EcoStatus.simulated, strings.simulatedReading),
              ),
              EcoSensorCard(
                title: strings.oxygenSymbol,
                icon: Icons.air,
                status: chip(EcoStatus.notInstalled, strings.notInstalled),
              ),
              EcoSensorCard(
                title: strings.oxygenSymbol,
                icon: Icons.air,
                status: chip(
                  EcoStatus.unavailable,
                  strings.unavailableInstalled,
                ),
              ),
              EcoSensorCard(
                title: strings.moisture,
                icon: Icons.water_drop_outlined,
                value: number.format(44),
                unit: strings.unitPercent,
                status: chip(EcoStatus.stale, strings.staleTelemetry),
                detail: strings.simulatedReading,
              ),
              EcoSensorCard(
                title: strings.temperatureProbe2,
                icon: Icons.device_thermostat,
                value: number.format(47),
                unit: strings.unitCelsius,
                status: chip(EcoStatus.live, strings.measuredReading),
              ),
            ],
          ),
          EcoGrid(
            minWidth: 215,
            maxColumns: 2,
            children: [
              for (final (title, icon, requested, confirmed, state, label) in [
                (
                  strings.mixer,
                  Icons.rotate_right,
                  strings.on,
                  strings.off,
                  EcoStatus.waiting,
                  strings.pendingConfirmation,
                ),
                (
                  strings.heatingPads,
                  Icons.local_fire_department_outlined,
                  strings.off,
                  strings.off,
                  EcoStatus.off,
                  strings.off,
                ),
                (
                  strings.waterSprayer,
                  Icons.water_drop_outlined,
                  strings.on,
                  strings.unavailable,
                  EcoStatus.fault,
                  strings.faultStatus,
                ),
              ])
                EcoActuatorCard(
                  title: title,
                  icon: icon,
                  requested: strings.labelValue(
                    strings.requestedState,
                    requested,
                  ),
                  confirmed: strings.labelValue(
                    strings.confirmedState,
                    confirmed,
                  ),
                  statuses: [chip(state, label)],
                ),
              EcoActuatorCard(
                title: strings.ventilationFan,
                icon: Icons.air,
                statuses: [chip(EcoStatus.on, strings.on)],
                requested: strings.labelValue(
                  strings.requestedState,
                  strings.on,
                ),
                confirmed: strings.labelValue(
                  strings.confirmedState,
                  strings.on,
                ),
                reasons: [strings.periodicAeration, strings.highAmmonia],
              ),
              EcoBatchCard(
                title: strings.bufferBatch,
                identifier: strings.batchIdentifier(batchNumber.format(2)),
                status: chip(EcoStatus.active, strings.collecting),
                detail: strings.formattedReading(
                  number.format(collectedGrams),
                  strings.unitGrams,
                ),
              ),
              EcoProgressCard(
                title: strings.preparationProgress,
                value: preparation,
                valueLabel: NumberFormat.percentPattern(
                  strings.localeName,
                ).format(preparation),
                detail: strings.formattedReading(
                  '${number.format(collectedGrams)} / ${number.format(targetGrams)}',
                  strings.unitGrams,
                ),
              ),
              EcoAlertCard(
                title: strings.notifications,
                message: strings.highAmmonia,
                timestamp: previewTime,
                status: chip(EcoStatus.warning, strings.warningStatus),
              ),
            ],
          ),
          const SizedBox(height: EcoSpace.lg),
          EcoSectionHeader(title: strings.connectionsTitle),
          EcoGrid(
            minWidth: 215,
            children: [
              EcoConnectionBanner(
                title: strings.simulationOnly,
                status: chip(
                  EcoStatus.simulated,
                  strings.simulatedTelemetryLive,
                ),
                timestamp: previewTime,
              ),
              EcoConnectionBanner(
                title: strings.connection,
                status: chip(EcoStatus.live, strings.deviceConnected),
                timestamp: previewTime,
              ),
              EcoConnectionBanner(
                title: strings.simulationOnly,
                status: chip(EcoStatus.stale, strings.staleTelemetry),
                timestamp: previewTime,
              ),
              EcoConnectionBanner(
                title: strings.simulationOnly,
                status: chip(
                  EcoStatus.disconnected,
                  strings.deviceDisconnected,
                ),
              ),
            ],
          ),
          const SizedBox(height: EcoSpace.lg),
          EcoSectionHeader(title: strings.feedbackTitle),
          EcoGrid(
            minWidth: 215,
            children: [
              EcoEmptyState(title: strings.noAlerts),
              EcoLoadingState(label: strings.loadingStatus),
              EcoErrorState(
                title: strings.errorTitle,
                message: strings.errorDetail,
                action: EcoSecondaryButton(
                  label: strings.showcaseDetail,
                  onPressed: previewDetails,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
