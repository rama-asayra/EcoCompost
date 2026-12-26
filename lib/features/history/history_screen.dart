import 'package:flutter/material.dart';
import '../../domain/machine_models.dart';
import '../../data/simulation/batch_archive.dart';
import '../../data/simulation/simulation_engine.dart';
import '../../l10n/eco_localizations.dart';
import '../dashboard/machine_presentation.dart';
import 'history_projection.dart';
import 'history_batch_card.dart';
export 'history_projection.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.snapshot,
    this.archive,
    this.currentRunId,
    this.archiveFailed = false,
    this.onRetryArchive,
    this.onNotifications,
  });
  final void Function(String run, String batch)? onNotifications;
  final MachineSnapshot snapshot;
  final BatchArchive? archive;
  final String? currentRunId;
  final bool archiveFailed;
  final VoidCallback? onRetryArchive;
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  String query = '';
  BatchStage? stage;
  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    final labels = MachinePresentation(s);
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    String tr(String en, String arabic) => ar ? arabic : en;
    final archivedEntries =
        widget.archive?.entries ?? const <Map<String, dynamic>>[];
    final archivedIds = {
      for (final e in archivedEntries)
        if (e['run'] == widget.currentRunId)
          SimulationArchiveCodec.readBatch(e['batch']).id,
    };
    final liveBatches = widget.snapshot.batches
        .where(
          (b) =>
              !archivedIds.contains(b.id) &&
              !(widget.archive?.isDeleted(widget.currentRunId ?? '', b.id) ??
                  false),
        )
        .toList();
    final p = HistoryProjection(widget.snapshot);

    final archivedBatches = <(Map<String, dynamic>, BatchRecord)>[];
    for (final entry in archivedEntries) {
      try {
        archivedBatches.add((
          entry,
          SimulationArchiveCodec.readBatch(entry['batch']),
        ));
      } catch (_) {
        // The affected archive card reports the failure below.
      }
    }
    String recordId(BatchRecord b) =>
        '${Uri.encodeComponent(widget.currentRunId ?? 'live')}:${Uri.encodeComponent(b.id)}';
    bool matches(BatchRecord b) =>
        (stage == null || b.stage == stage) &&
        b.id.toLowerCase().contains(query.trim().toLowerCase());
    final visibleRecords = liveBatches.where(matches).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final visibleArchived =
        archivedBatches.where((item) => matches(item.$2)).toList()
          ..sort((a, b) => b.$2.createdAt.compareTo(a.$2.createdAt));
    final completed = liveBatches
        .where(
          (b) =>
              b.stage == BatchStage.processed ||
              b.stage == BatchStage.discharged,
        )
        .toList();
    final evidence = <(HistoryProjection, BatchRecord)>[
      for (final b in completed) (p, b),
      for (final item in archivedBatches)
        if (item.$2.stage == BatchStage.processed ||
            item.$2.stage == BatchStage.discharged)
          (
            HistoryProjection(
              archivedSnapshot(item.$1, widget.snapshot.deviceId),
            ),
            item.$2,
          ),
    ];
    final durations = evidence
        .map((e) => e.$1.duration(e.$2))
        .whereType<Duration>()
        .toList();
    final reductions = evidence
        .map((e) => e.$1.reduction(e.$2))
        .whereType<double>()
        .toList();
    final totalDuration = durations.isEmpty
        ? null
        : durations.reduce((a, b) => a + b);
    String duration(Duration? d) => d == null
        ? s.unavailable
        : '${labels.number(d.inSeconds.toDouble(), 0)} ${s.reactorSeconds}';
    String stageName(BatchStage value) => switch (value) {
      BatchStage.collecting => s.collecting,
      BatchStage.preparing => tr('Preparing', 'التحضير'),
      BatchStage.transferring => s.transferring,
      BatchStage.processing => s.processing,
      BatchStage.processed => s.processingComplete2,
      BatchStage.discharged => s.discharged,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(s.batchRecords, style: Theme.of(context).textTheme.headlineSmall),
        if (widget.archiveFailed) Text(s.storageUnavailable),
        if (widget.archiveFailed && widget.onRetryArchive != null)
          TextButton(
            onPressed: widget.onRetryArchive,
            child: Text(tr('Retry archive', 'إعادة محاولة الأرشفة')),
          ),
        if (archivedBatches.length != archivedEntries.length)
          Text(s.storageUnavailable),
        if (widget.archive != null &&
            !widget.archive!.loaded &&
            !widget.archiveFailed)
          const CircularProgressIndicator(),
        Text(
          widget.snapshot.source == DataSource.simulated
              ? s.simulatedReading
              : s.measuredReading,
        ),
        Text(
          tr(
            'Only retained recorded history is shown. Older samples and events may be unavailable.',
            'يظهر السجل المسجل المحتفظ به فقط. قد لا تتوفر العينات والأحداث الأقدم.',
          ),
        ),
        TextField(
          key: const ValueKey('history-search'),
          decoration: InputDecoration(
            labelText: tr('Search batch ID', 'البحث بمعرّف الدفعة'),
          ),
          onChanged: (v) => setState(() => query = v),
        ),
        DropdownButtonFormField<BatchStage?>(
          isExpanded: true,
          initialValue: stage,
          decoration: InputDecoration(labelText: tr('Status', 'الحالة')),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(tr('All statuses', 'كل الحالات')),
            ),
            for (final value in BatchStage.values)
              DropdownMenuItem(value: value, child: Text(stageName(value))),
          ],
          onChanged: (v) => setState(() => stage = v),
        ),
        const SizedBox(height: 16),
        Text(
          tr('Completed batch analytics', 'تحليلات الدفعات المكتملة'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(
          '${tr('Completed batches', 'الدفعات المكتملة')}: ${labels.number((completed.length + archivedBatches.where((item) => item.$2.stage == BatchStage.processed || item.$2.stage == BatchStage.discharged).length).toDouble(), 0)}',
        ),
        Text(
          '${tr('Total processing duration', 'إجمالي مدة المعالجة')}: ${duration(totalDuration)} (${labels.number(durations.length.toDouble(), 0)})',
        ),
        Text(
          '${tr('Average processing duration', 'متوسط مدة المعالجة')}: ${duration(durations.isEmpty ? null : Duration(microseconds: totalDuration!.inMicroseconds ~/ durations.length))}',
        ),
        Text(
          '${tr('Total mass reduction', 'إجمالي انخفاض الكتلة')}: ${labels.grams(reductions.isEmpty ? null : reductions.reduce((a, b) => a + b))} (${labels.number(reductions.length.toDouble(), 0)})',
        ),
        Text(
          '${tr('Average mass reduction', 'متوسط انخفاض الكتلة')}: ${labels.grams(reductions.isEmpty ? null : reductions.reduce((a, b) => a + b) / reductions.length)}',
        ),
        Text(
          tr(
            'Counts in parentheses show batches with recorded evidence. Missing evidence is excluded from totals and averages.',
            'توضح الأعداد بين قوسين الدفعات ذات الأدلة المسجلة. تُستبعد الأدلة المفقودة من الإجماليات والمتوسطات.',
          ),
        ),
        if (visibleRecords.isEmpty && visibleArchived.isEmpty)
          Text(
            tr('No matching recorded batches', 'لا توجد دفعات مسجلة مطابقة'),
          ),
        for (final item in visibleArchived)
          HistoryBatchCard(
            key: ValueKey<Object>((widget.snapshot.deviceId, item.$1['id'])),
            identity: (widget.snapshot.deviceId, item.$1['id']),
            snapshot: archivedSnapshot(item.$1, widget.snapshot.deviceId),
            batch: item.$2,
            archived: true,
            onNotifications: widget.onNotifications == null
                ? null
                : () => widget.onNotifications!(
                    item.$1['run'] as String,
                    item.$2.id,
                  ),
            onDelete: () => _deleteArchived(item.$1['id'] as String),
          ),
        for (final batch in visibleRecords)
          HistoryBatchCard(
            key: ValueKey<Object>((widget.snapshot.deviceId, recordId(batch))),
            identity: (widget.snapshot.deviceId, recordId(batch)),
            snapshot: p.batchSnapshot(batch),
            batch: batch,
            archived: false,
            onNotifications: widget.onNotifications == null
                ? null
                : () => widget.onNotifications!(
                    widget.currentRunId ?? '',
                    batch.id,
                  ),
          ),
      ],
    );
  }

  Future<void> _deleteArchived(String id) async {
    final archive = widget.archive;
    if (archive == null) return;
    final s = EcoLocalizations.of(context);
    final ar = s.localeName.startsWith('ar');
    String tr(String en, String arabic) => ar ? arabic : en;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('Delete archived batch?', 'حذف الدفعة المؤرشفة؟')),
        content: Text(
          tr(
            'This permanently removes its archived readings and events.',
            'سيؤدي هذا إلى حذف القراءات والأحداث المؤرشفة نهائياً.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(tr('Delete', 'حذف')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await archive.delete(id);
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(s.storageUnavailable)));
      }
    }
  }
}
