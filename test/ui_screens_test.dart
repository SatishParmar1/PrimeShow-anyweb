// Every screen at every size: no layout overflow and no error anywhere.
// With --dart-define=SHOTS=<folder> each screen is also saved as a picture.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:prime/screens/sign_in_screen.dart';
import 'package:prime/widgets/offline_view.dart';

import 'harness.dart';

void main() {
  setUpAll(loadFonts);

  for (final s in allScreens) {
    group(s.name, () {
      testWidgets('intro', (t) async {
        await resetApp(sites: const [], introSeen: false);
        await startApp(t, screen: s);
        await shot(t, '${s.name}/01-intro-1');
        for (var i = 2; i <= 3; i++) {
          final next = find.text('Next');
          if (next.evaluate().isEmpty) break;
          await t.tap(next.first);
          await settle(t);
          await shot(t, '${s.name}/01-intro-$i');
        }
      });

      testWidgets('empty lobby and add link', (t) async {
        await resetApp(sites: const []);
        await startApp(t, screen: s);
        await shot(t, '${s.name}/02-lobby-empty-tour');
        await skipTours(t);
        await shot(t, '${s.name}/02-lobby-empty');
        await tapText(t, 'Add link');
        await shot(t, '${s.name}/03-add-link');
        // Saving with nothing typed shows the field's error.
        await tapText(t, s.tv ? 'Save' : 'Save link', last: true);
        await shot(t, '${s.name}/03-add-link-error');
      });

      testWidgets('lobby, options, folders', (t) async {
        await resetApp();
        await startApp(t, screen: s);
        await shot(t, '${s.name}/04-lobby-tour');
        await skipTours(t);
        await shot(t, '${s.name}/04-lobby');
        if (find.byTooltip('Options for Board').evaluate().isNotEmpty) {
          await tapTooltip(t, 'Options for Board');
          await shot(t, '${s.name}/05-link-menu');
          await pressBack(t);
        }
        await t.ensureVisible(find.text('Daybook').first);
        await t.pump();
        await t.longPress(find.text('Daybook').first);
        await settle(t);
        await shot(t, '${s.name}/05-link-options');
        await tapText(t, 'Update');
        await shot(t, '${s.name}/06-update-link');
      });

      testWidgets('privacy screens', (t) async {
        await resetApp(toursSeen: true);
        await startApp(t, screen: s);
        await tapTooltip(t, 'Settings');
        await shot(t, '${s.name}/07-settings');
        await tapText(t, 'Privacy and security');
        await shot(t, '${s.name}/07-privacy');
        await tapText(t, 'Redirect rules');
        await shot(t, '${s.name}/08-redirect-rules');
        await pressBack(t);
        await pressBack(t);
        await tapText(t, 'Cookies and site data');
        await shot(t, '${s.name}/09-cookies');
        await pressBack(t);
        await t.scrollUntilVisible(
          find.text('Erase all links and site data'),
          160,
        );
        await tapText(t, 'Erase all links and site data');
        await shot(t, '${s.name}/10-erase-dialog');
      });

      testWidgets('site page and its menu', (t) async {
        await resetApp();
        await startApp(t, screen: s);
        await skipTours(t);
        await tapText(t, 'Board', last: true);
        await shot(t, '${s.name}/11-site-tour');
        await skipTours(t);
        await shot(t, '${s.name}/11-site');
        final more = find.text('More');
        // TV: the side rail holds these; it is tested in the flow tests.
        if (s.tv || more.evaluate().isEmpty) return;
        await t.tap(more.last);
        await settle(t);
        await shot(t, '${s.name}/12-site-menu');
        await tapText(t, 'Site settings');
        await shot(t, '${s.name}/13-site-settings');
        await pressBack(t);
        await t.tap(find.text('More').last);
        await settle(t);
        await tapText(t, 'Text 100%');
        await shot(t, '${s.name}/14-text-size');
        await pressBack(t);
        await t.tap(find.text('More').last);
        await settle(t);
        await tapText(t, 'Find');
        await t.enterText(find.byType(TextField).last, 'hello');
        await settle(t);
        await shot(t, '${s.name}/15-find');
        await tapTooltip(t, 'Close find');
        await t.tap(find.text('More').last);
        await settle(t);
        await tapText(t, 'Edit tabs');
        await shot(t, '${s.name}/16-edit-tabs');
      });

      testWidgets('sign-in sheet and offline page', (t) async {
        await resetApp(toursSeen: true);
        await startApp(t, screen: s);
        final nav = t.state<NavigatorState>(find.byType(Navigator).first);
        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => SignInScreen(
              url: Uri.parse('https://accounts.google.com/o/oauth2/auth'),
              ownsHost: (h) => h == 'board.example.com',
            ),
          ),
        );
        await settle(t);
        await shot(t, '${s.name}/17-sign-in');
        await tapTooltip(t, 'Cancel sign-in');
        expect(find.byType(SignInScreen), findsNothing);

        nav.push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: OfflineView(
                isOffline: true,
                siteName: 'Board',
                onRetry: () {},
              ),
            ),
          ),
        );
        await settle(t);
        await shot(t, '${s.name}/18-offline');
      });
    });
  }
}
