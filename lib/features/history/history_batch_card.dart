import 'package:flutter/material.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import '../dashboard/simulation_labels.dart';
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
    final alerts = snapshot.alerts.where((a) => a.batchId == batch.id).toList()
      ..sort((a, b) => a.raisedAt.compareTo(b.raisedAt));
    final trendSnapshot = p.batchSnapshot(batch);
    String time(DateTime? at) => at == null ? s.unavailable : labels.clock(at);
    return Card(
      child: ExpansionTile(
        key: PageStorageKey<Object>(('history-expansion', identity)),
        title: Text(
          '${labels.batchId(batch.id)}${archived ? ' · ${tr('Archived simulation', 'محاكاة مؤرشفة')}' : ''}',
        ),
        subtitle: Text(status),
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
          ReactorTrend(
            key: ValueKey(('history-trend', identity)),
            overview: ReactorOverview(trendSnapshot, held: true),
          ),
          Text(
            tr('Events and faults', 'الأحداث والأعطال'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (p.events(batch).isEmpty) Text(s.unavailable),
          for (final event
              in p
                  .events(batch)
                  .reversed
                  .where(
                    (e) =>
                        e.kind == ProcessEventKind.fault ||
                        e.kind == ProcessEventKind.discharge ||
                        (e.kind == ProcessEventKind.transition &&
                            const {
                              'processing_complete',
                              'readiness_verified',
                            }.contains(e.reasonCode)),
                  ))
            Padding(
              key: ValueKey(('history-event', identity, event.id)),
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    [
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
                ],
              ),
            ),
          Text(s.notifications, style: Theme.of(context).textTheme.titleMedium),
          if (alerts.isEmpty) Text(s.unavailable),
          for (final alert in alerts)
            Text(
              [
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
