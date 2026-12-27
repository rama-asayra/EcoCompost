import 'package:flutter/material.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
import '../reactor/reactor_labels.dart';
import '../reactor/reactor_overview.dart';
import '../reactor/reactor_trend.dart';
import 'history_projection.dart';

/// One stable record subtree, shared by live fallback and archived evidence.
/// PageStorage identities are distinct from the dashboard scroll offset.
class HistoryBatchCard extends StatelessWidget {
  const HistoryBatchCard({
    super.key,
    required this.snapshot,
    required this.batch,
    required this.identity,
    required this.archived,
    this.onDelete,
    this.onNotifications,
  });
  final MachineSnapshot snapshot;
  final BatchRecord batch;
  final Object identity;
  final bool archived;
  final VoidCallback? onDelete, onNotifications;

  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final p = HistoryProjection(snapshot);
    final ar = s.localeName.startsWith('ar');
    String tr(String en, String arabic) => ar ? arabic : en;
    String duration(Duration? d) => d == null
        ? s.unavailable
        : '${labels.number(d.inSeconds.toDouble(), 0)} ${s.reactorSeconds}';
    final status = switch (batch.stage) {
      BatchStage.collecting => s.collecting,
      BatchStage.preparing => tr('Preparing', 'التحضير'),
      BatchStage.transferring => s.transferring,
      BatchStage.processing => s.processing,
      BatchStage.processed => s.processingComplete2,
      BatchStage.discharged => s.discharged,
    };
    final samples =
        snapshot.recentSamples.where((v) => v.batchId == batch.id).toList()
          ..sort((a, b) => a.observedAt.compareTo(b.observedAt));
    final alerts = snapshot.alerts.where((a) => a.batchId == batch.id).toList()
      ..sort((a, b) => a.raisedAt.compareTo(b.raisedAt));
    final trendSnapshot = p.batchSnapshot(batch);
    String reading(SensorSample sample) => [
      sample.sensorId,
      labels.clock(sample.observedAt),
      sample.value == null
          ? '${s.unavailable} ${reactorUnit(sample.unit, s)}'
          : s.formattedReading(
              labels.number(sample.value!, 2),
              reactorUnit(sample.unit, s),
            ),
      switch (sample.quality) {
        SampleQuality.measured => s.measuredReading,
        SampleQuality.simulated => s.simulatedReading,
        SampleQuality.unavailable => s.unavailable,
      },
    ].join(' · ');
    String time(DateTime? at) => at == null ? s.unavailable : labels.clock(at);
    return Card(
      child: ExpansionTile(
        key: PageStorageKey<Object>(('history-expansion', identity)),
        title: Text(
          '${labels.batchId(batch.id)}${archived ? ' · ${tr('Archived simulation', 'محاكاة مؤرشفة')}' : ''}',
        ),
        subtitle: Text('$status · ${labels.clock(batch.updatedAt)}'),
        childrenPadding: const EdgeInsets.all(16),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onNotifications != null)
            TextButton.icon(
              onPressed: onNotifications,
              icon: const Icon(Icons.notifications_outlined),
              label: Text(s.notifications),
            ),
          if (onDelete != null)
            TextButton.icon(
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline),
              label: Text(tr('Delete archive', 'حذف الأرشيف')),
            ),
          Text(
            '${tr('Created', 'تاريخ الإنشاء')}: ${labels.clock(batch.createdAt)}',
          ),
          Text(
            '${tr('Processing duration', 'مدة المعالجة')}: ${duration(p.duration(batch))}',
          ),
          Text('${s.organicWeight}: ${labels.grams(batch.organicGrams)}'),
          Text(
            '${tr('Initial reactor weight', 'وزن المفاعل الأولي')}: ${labels.grams(p.initialWeight(batch))}',
          ),
          Text('${s.outputWeight}: ${labels.grams(batch.outputGrams)}'),
          Text(
            '${tr('Mass reduction', 'انخفاض الكتلة')}: ${labels.grams(p.reduction(batch))}',
          ),
          Text(
            '${s.sawdustTargetActual}: ${labels.grams(batch.sawdustTargetGrams)} / ${labels.grams(batch.sawdustGrams)}',
          ),
          Text('${s.reactorMaturity}: ${labels.maturity(batch)}'),
          if (snapshot.readiness.isEmpty)
            Text(
              tr(
                'Individual historical maturity criteria were not recorded.',
                'لم تُسجل معايير النضج الفردية التاريخية.',
              ),
            ),
          for (final item in snapshot.readiness.entries)
            ListTile(
              title: Text(switch (item.key) {
                ReadinessCriterion.processingComplete => s.processingComplete,
                ReadinessCriterion.verificationEvidence =>
                  s.reactorExternalEvidence,
                ReadinessCriterion.sensorsAvailable => s.sensorsAvailable,
                ReadinessCriterion.temperature => s.temperature,
                ReadinessCriterion.moisture => s.moisture,
                ReadinessCriterion.oxygen => s.oxygen,
                ReadinessCriterion.ammonia => s.ammonia,
                ReadinessCriterion.actuatorsStopped => s.actuatorsStopped,
              }),
              subtitle: Text(switch (item.value) {
                CriterionStatus.met => s.reactorSatisfied,
                CriterionStatus.unmet => s.reactorUnsatisfied,
                CriterionStatus.notMeasured => s.reactorInsufficient,
              }),
            ),
          ReactorTrend(
            key: ValueKey(('history-trend', identity)),
            overview: ReactorOverview(trendSnapshot, held: true),
          ),
          ExpansionTile(
            key: PageStorageKey<Object>(('history-readings', identity)),
            title: Text(
              '${tr('Recorded readings', 'القراءات المسجلة')} (${labels.number(samples.length.toDouble(), 0)})',
            ),
            children: [
              if (samples.isEmpty) Text(s.noReadingsAvailable),
              for (final sample in samples) Text(reading(sample)),
            ],
          ),
          Text(
            tr('Events and faults', 'الأحداث والأعطال'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (p.events(batch).isEmpty) Text(s.unavailable),
          for (final event in p.events(batch).reversed)
            Padding(
              key: ValueKey(('history-event', identity, event.id)),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    [
                      event.id,
                      labels.subsystem(event.subsystem),
                      switch (event.kind) {
                        ProcessEventKind.transition => tr(
                          'Transition',
                          'انتقال الحالة',
                        ),
                        ProcessEventKind.automaticAction => tr(
                          'Automatic action',
                          'إجراء تلقائي',
                        ),
                        ProcessEventKind.discharge => s.discharged,
                        ProcessEventKind.fault => s.faultStatus,
                        ProcessEventKind.command => s.controlMaintenance,
                      },
                      if (event.reasonCode != null)
                        simulationLabel(event.reasonCode!, s),
                    ].join(' · '),
                  ),
                  Text('${tr('Started', 'البداية')}: ${time(event.startedAt)}'),
                  if (event.endedAt != null)
                    Text('${tr('Ended', 'النهاية')}: ${time(event.endedAt)}'),
                  if (event.result != null)
                    Text(commandLabel(event.result!, s)),
                  if (event.outputGrams != null)
                    Text(
                      '${s.outputWeight}: ${labels.grams(event.outputGrams)}',
                    ),
                  if (event.trigger != null)
                    Text(
                      '${tr('Trigger', 'المحفز')}: ${reading(event.trigger!)}',
                    ),
                  if (event.threshold != null)
                    Text(
                      '${s.reactorThreshold}: ${labels.number(event.threshold!, 2)}${event.trigger == null ? '' : ' ${reactorUnit(event.trigger!.unit, s)}'}',
                    ),
                  if (event.actuator case final actuator?) ...[
                    Text(labels.actuator(actuator.kind)),
                    Text(
                      '${s.requestedState}: ${labels.position(actuator.commanded)} · ${time(actuator.commandedAt)}',
                    ),
                    Text(
                      '${s.confirmedState}: ${labels.position(actuator.confirmed)} · ${time(actuator.confirmedAt)}',
                    ),
                    for (final demand in actuator.demands)
                      Text(
                        [
                          labels.controlReason(demand.reason),
                          if (demand.reading != null) reading(demand.reading!),
                          if (demand.threshold != null)
                            '${s.reactorThreshold}: ${labels.number(demand.threshold!, 2)}',
                        ].join(' · '),
                      ),
                  ],
                ],
              ),
            ),
          Text(s.notifications, style: Theme.of(context).textTheme.titleMedium),
          if (alerts.isEmpty) Text(s.unavailable),
          for (final alert in alerts)
            Text(
              [
                alert.id,
                simulationLabel(alert.code, s),
                switch (alert.severity) {
                  AlertSeverity.information => tr('Information', 'معلومات'),
                  AlertSeverity.warning => s.warningStatus,
                  AlertSeverity.critical => s.faultStatus,
                },
                if (alert.subsystem != null) labels.subsystem(alert.subsystem!),
                '${tr('Raised', 'تاريخ التنبيه')}: ${time(alert.raisedAt)}',
                '${tr('Resolved', 'تاريخ الحل')}: ${time(alert.resolvedAt)}',
              ].join(' · '),
            ),
        ],
      ),
    );
  }
}
