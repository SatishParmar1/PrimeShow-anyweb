import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime/models/site_group_session.dart';
import 'package:prime/screens/web_shell.dart';

import 'harness.dart';

void main() {
  test('group remembers only allowed pages from signed-in member sites', () {
    final [daybook, board] = seedSites;
    final group = SiteGroupSession([daybook.id, daybook.id]);
    expect(group.siteIds, [daybook.id]);
    const page = 'https://daybook.example.com/dashboard';

    group.rememberPage(daybook, page, keepSignedIn: true);
    expect(group.pageFor(daybook, keepSignedIn: true), page);
    group.rememberPage(board, board.url, keepSignedIn: true);
    expect(group.pageFor(board, keepSignedIn: true), isNull);
    group.rememberPage(daybook, board.url, keepSignedIn: true);
    expect(group.pageFor(daybook, keepSignedIn: true), isNull);

    group.rememberPage(daybook, page, keepSignedIn: true);
    expect(group.pageFor(daybook, keepSignedIn: false), isNull);
    expect(group.pageFor(daybook, keepSignedIn: true), isNull);
  });

  testWidgets('group switches tabs and remembers the page within the group', (
    tester,
  ) async {
    await resetApp(toursSeen: true);
    final [daybook, board] = seedSites;
    const page = 'https://daybook.example.com/dashboard';
    var groupExits = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => WebShell(
                  site: daybook,
                  initialUrl: page,
                  groupSiteIds: [daybook.id, board.id],
                  onGroupExit: () => groupExits++,
                ),
              ),
            ),
            child: const Text('Open sites'),
          ),
        ),
      ),
    );
    await tapText(tester, 'Open sites');
    await tapText(tester, board.name);
    expect(tester.widget<WebShell>(find.byType(WebShell)).site, board);
    expect(find.text('web page', skipOffstage: false), findsOneWidget);
    await tapText(tester, daybook.name);
    expect(tester.widget<WebShell>(find.byType(WebShell)).initialUrl, page);
    expect(find.text('web page', skipOffstage: false), findsOneWidget);
    expect(groupExits, 0);
    await tapText(tester, 'More');
    await tapText(tester, 'My links');
    expect(groupExits, 1);
    expect(tester.takeException(), isNull);
  });
}
