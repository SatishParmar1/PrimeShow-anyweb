import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/design/design.dart';
import 'package:prime/screens/notifications_screen.dart';
import 'package:prime/services/push/notification_inbox.dart';
import 'package:prime/services/push/push_store.dart';

void main() {
  Future<NotificationInbox> pump(
    WidgetTester tester, {
    List<String> ids = const [],
    bool separateDays = false,
  }) async {
    final inbox = NotificationInbox(MemoryKeyValue());
    final today = DateTime.now();
    for (final (index, id) in ids.indexed) {
      await inbox.add(
        id: id,
        title: 'Title $id',
        body: 'Body $id',
        receivedAt: DateTime(
          today.year,
          today.month,
          today.day - (separateDays ? index : 0),
          12,
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        theme: LbTheme.light(),
        home: NotificationsScreen(inbox: inbox),
      ),
    );
    await tester.pumpAndSettle();
    return inbox;
  }

  Future<void> selectAction(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('Notification actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('empty state', (tester) async {
    await pump(tester);
    expect(find.text('Notifications'), findsOneWidget);
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(find.text('Clear all'), findsNothing);
  });

  testWidgets('groups notifications by date and shows unread labels', (
    tester,
  ) async {
    await pump(tester, ids: ['a', 'b'], separateDays: true);
    expect(find.text('Title a'), findsOneWidget);
    expect(find.text('Body b'), findsOneWidget);
    expect(find.text('2 unread'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.textContaining('Unread ·'), findsNWidgets(2));
  });

  testWidgets('tapping a row marks it read', (tester) async {
    final inbox = await pump(tester, ids: ['a', 'b']);
    await tester.tap(find.text('Title a'));
    await tester.pumpAndSettle();
    expect(inbox.unreadCount, 1);
    expect(find.text('1 unread'), findsOneWidget);
  });

  testWidgets('mark all as read', (tester) async {
    final inbox = await pump(tester, ids: ['a', 'b']);
    await selectAction(tester, 'Mark all as read');
    expect(inbox.unreadCount, 0);
    expect(find.textContaining('Unread ·'), findsNothing);
  });

  testWidgets('clear all asks first; Cancel keeps them', (tester) async {
    final inbox = await pump(tester, ids: ['a']);
    await selectAction(tester, 'Clear all');
    expect(find.text('Clear all notifications?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(inbox.items, hasLength(1));

    await selectAction(tester, 'Clear all');
    await tester.tap(find.text('Clear'));
    await tester.pumpAndSettle();
    expect(inbox.items, isEmpty);
    expect(find.text('No notifications yet'), findsOneWidget);
    expect(find.text('Notifications cleared'), findsOneWidget);
  });
}
