import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../data/simulation/notification_store.dart';
import '../../domain/machine_models.dart';
import '../../l10n/eco_localizations.dart';
import '../../core/design_system/components.dart';
import '../dashboard/simulation_labels.dart';

class NotificationCenter extends StatefulWidget {
  const NotificationCenter({
    super.key,
    required this.store,
    required this.onOpen,
    this.run,
    this.batch,
  });
  final String? run, batch;
  final NotificationStore store;
  final ValueChanged<RecordedNotification> onOpen;
  @override
  State<NotificationCenter> createState() => _NotificationCenterState();
}

class _NotificationCenterState extends State<NotificationCenter> {
  String filter = 'all';
  AlertSeverity? severity;
  @override
  Widget build(BuildContext context) {
    final s = EcoLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(s.notifications)),
      body: ListenableBuilder(
        listenable: widget.store,
        builder: (context, _) {
          final store = widget.store;
          final rows = store.entries.where(
            (n) =>
                (widget.run == null || n.run == widget.run) &&
                (widget.batch == null || n.batch == widget.batch) &&
                (severity == null || n.severity == severity) &&
                switch (filter) {
                  'unread' => !n.read,
                  'active' => n.alert && n.resolvedAt == null,
                  'resolved' => n.alert && n.resolvedAt != null,
                  'ack' => n.acknowledged,
                  _ => true,
                },
          );
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 840),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(s.simulationOnly),
                  if (widget.batch != null)
                    Text(s.labelValue(s.batch, widget.batch!)),
                  if (!store.loaded && !store.failed)
                    const LinearProgressIndicator(),
                  if (store.failed) ...[
                    Text(s.storageUnavailable),
                    TextButton(
                      onPressed: store.load,
                      child: Text(s.notificationRetry),
                    ),
                  ],
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final item in [
                        ('all', s.notificationAll),
                        ('unread', s.notificationUnread),
                        ('active', s.notificationActive),
                        ('resolved', s.notificationResolved),
                        ('ack', s.acknowledged),
                      ])
                        FilterChip(
                          label: Text(item.$2),
                          selected: filter == item.$1,
                          onSelected: (_) => setState(() => filter = item.$1),
                        ),
                    ],
                  ),
                  DropdownButton<AlertSeverity?>(
                    isExpanded: true,
                    value: severity,
                    items: [
                      DropdownMenuItem(
                        value: null,
                        child: Text(s.notificationAllSeverities),
                      ),
                      for (final v in AlertSeverity.values)
                        DropdownMenuItem(
                          value: v,
                          child: Text(_severity(v, s)),
                        ),
                    ],
                    onChanged: (v) => setState(() => severity = v),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: store.unread == 0 ? null : store.readAll,
                      child: Text(s.notificationReadAll),
                    ),
                  ),
                  if (rows.isEmpty) EcoEmptyState(title: s.noAlerts),
                  for (final n in rows)
                    EcoCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(switch (n.severity) {
                              AlertSeverity.critical => Icons.error_outline,
                              AlertSeverity.warning => Icons.warning_amber,
                              _ => Icons.info_outline,
                            }),
                            title: Text(
                              simulationLabel(n.code, s),
                              style: TextStyle(
                                fontWeight: n.read
                                    ? FontWeight.normal
                                    : FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              '${_severity(n.severity, s)} · ${n.read ? s.notificationRead : s.notificationUnread}\n${DateFormat.yMMMd(s.localeName).add_jm().format(n.time.toLocal())}',
                            ),
                            onTap: () {
                              store.markRead(n.id);
                              widget.onOpen(n);
                            },
                          ),
                          if (n.batch != null)
                            Text(s.labelValue(s.batch, n.batch!)),
                          if (n.alert)
                            Text(
                              '${n.resolvedAt == null ? s.notificationActive : s.notificationResolved} · ${n.acknowledged ? s.acknowledged : s.notificationUnacknowledged}',
                            ),
                          Wrap(
                            spacing: 8,
                            children: [
                              TextButton(
                                onPressed: () => store.markRead(n.id, !n.read),
                                child: Text(
                                  n.read
                                      ? s.notificationMarkUnread
                                      : s.notificationMarkRead,
                                ),
                              ),
                              if (n.alert && !n.acknowledged)
                                TextButton(
                                  onPressed: () => store.acknowledge(n.id),
                                  child: Text(s.notificationAcknowledge),
                                ),
                              TextButton(
                                onPressed: () {
                                  store.markRead(n.id);
                                  widget.onOpen(n);
                                },
                                key: ValueKey('open-notification-${n.id}'),
                                child: Text(s.notificationOpen),
                              ),
                            ],
                          ),
                          ExpansionTile(
                            title: Text(s.notificationEvidence),
                            children: [
                              SelectableText('${n.code}\n${n.id}'),
                              if (n.resolvedAt != null)
                                Text(
                                  '${s.notificationResolved}: ${DateFormat.yMMMd(s.localeName).add_jm().format(n.resolvedAt!.toLocal())}',
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _severity(AlertSeverity v, EcoLocalizations s) => switch (v) {
    AlertSeverity.information => s.notificationInformation,
    AlertSeverity.warning => s.warningStatus,
    AlertSeverity.critical => s.notificationCritical,
  };
}
