import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/push/notification_inbox.dart';
import '../services/push/push_notifications.dart';
import '../utils/app_device.dart';

enum _InboxAction { markRead, clear }

/// The notifications this device received, newest first. Tapping one marks
/// it read and opens its link. Kept on the device only.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.backLabel = 'Links', this.inbox});

  final String backLabel;

  /// For tests; the app's inbox otherwise.
  final NotificationInbox? inbox;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotificationInbox get _inbox =>
      widget.inbox ?? PushNotifications.instance.inbox;

  @override
  void initState() {
    super.initState();
    _inbox.load();
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _clearAll() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear all notifications?'),
        content: const Text(
          'They are removed from this device. This cannot be undone.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LbColors.dangerBg,
              foregroundColor: LbColors.danger,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _inbox.clear();
    if (mounted) _snack('Notifications cleared');
  }

  Future<void> _open(InboxItem item) async {
    await _inbox.markRead(item.id);
    final link = item.link;
    if (link == null || !mounted) return;
    // Back to the Lobby, which opens notification links.
    Navigator.of(context).popUntil((r) => r.isFirst);
    PushNotifications.instance.openLink(link);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _inbox,
      builder: (context, _) {
        final items = _inbox.items;
        final unread = _inbox.unreadCount;
        final today = DateUtils.dateOnly(DateTime.now());
        final yesterday = DateTime(today.year, today.month, today.day - 1);
        final dates = <DateTime, List<InboxItem>>{};
        for (final item in items) {
          final day = DateUtils.dateOnly(item.receivedAt.toLocal());
          dates.putIfAbsent(day, () => []).add(item);
        }
        return LbSettingsPage(
          title: 'Notifications',
          backLabel: widget.backLabel,
          subtitle: unread == 0 ? null : '$unread unread',
          actions: [
            if (items.isNotEmpty)
              PopupMenuButton<_InboxAction>(
                tooltip: 'Notification actions',
                icon: const Icon(Icons.more_horiz_rounded),
                onSelected: (action) async {
                  switch (action) {
                    case _InboxAction.markRead:
                      await _inbox.markAllRead();
                    case _InboxAction.clear:
                      await _clearAll();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _InboxAction.markRead,
                    enabled: unread > 0,
                    child: const Text('Mark all as read'),
                  ),
                  const PopupMenuItem(
                    value: _InboxAction.clear,
                    child: Text(
                      'Clear all',
                      style: TextStyle(color: LbColors.danger),
                    ),
                  ),
                ],
              ),
          ],
          children: [
            if (!_inbox.loaded)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: LbSpace.xxl),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (items.isEmpty)
              const _Empty()
            else ...[
              for (final group in dates.entries) ...[
                LbGroupLabel(
                  group.key == today
                      ? 'Today'
                      : group.key == yesterday
                      ? 'Yesterday'
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(group.key),
                ),
                LbGroup(
                  radius: LbRadius.lg,
                  children: [
                    for (final item in group.value)
                      _NotificationRow(
                        key: ValueKey(item.id),
                        item: item,
                        onTap: !item.read || item.link != null
                            ? () => _open(item)
                            : null,
                      ),
                  ],
                ),
              ],
            ],
          ],
        );
      },
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({super.key, required this.item, this.onTap});

  final InboxItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final unread = !item.read;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(item.receivedAt.toLocal()),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 160),
      color: unread
          ? Color.alphaBlend(
              LbColors.plum.withValues(alpha: 0.055),
              LbColors.card,
            )
          : LbColors.card,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          focusColor: LbColors.segmentTrack,
          child: Padding(
            padding: const EdgeInsets.all(LbSpace.md),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.only(
                      top: LbSpace.xs,
                      right: LbSpace.sm,
                    ),
                    child: Icon(
                      Icons.circle,
                      size: AppDevice.isTv ? 12 : 8,
                      color: unread ? LbColors.plum : Colors.transparent,
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title.isEmpty ? item.body : item.title,
                        style: unread ? LbType.bodyStrong : LbType.bodyMedium,
                      ),
                      if (item.title.isNotEmpty && item.body.isNotEmpty) ...[
                        const SizedBox(height: LbSpace.xxs),
                        Text(
                          item.body,
                          style: LbType.body.copyWith(
                            color: LbColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: LbSpace.xs),
                      Text(
                        unread ? 'Unread · $time' : time,
                        style: LbType.caption.copyWith(
                          color: unread
                              ? LbColors.plum
                              : LbColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (item.link != null) ...[
                  const SizedBox(width: LbSpace.xs),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: LbColors.textMuted,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: LbSpace.xxl),
      child: Column(
        children: [
          const LbStateIcon(icon: Icons.notifications_none_rounded),
          const SizedBox(height: LbSpace.md),
          Text('No notifications yet', style: LbType.stateTitle),
          const SizedBox(height: LbSpace.xs),
          Text(
            'Notifications you receive on this device will appear here.',
            textAlign: TextAlign.center,
            style: LbType.body.copyWith(color: LbColors.textSecondary),
          ),
        ],
      ),
    );
  }
}
