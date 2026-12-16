import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/app_telemetry.dart';
import '../services/privacy_store.dart';
import '../services/push/push_notifications.dart';
import '../services/site_data.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';
import 'cookies_screen.dart';
import 'link_backup_screen.dart';
import 'notifications_screen.dart';
import 'privacy_screen.dart';
import 'tv_link_receiver.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.onOpenLink});

  final ValueChanged<String> onOpenLink;

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(linkBankRoute<void>(context, screen));
  }

  void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _eraseAll(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase all links and site data?'),
        content: const Text(
          'This removes your saved links, folders, browsing preferences and '
          'website data from this device. You may be signed out of websites.',
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LbColors.danger,
              foregroundColor: LbColors.card,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Erase all'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await SiteStore.instance.removeAll();
    await PrivacyStore.instance.eraseAll();
    await SiteData.clearAll();
    if (context.mounted) {
      _showMessage(context, 'All links and site data erased');
    }
  }

  @override
  Widget build(BuildContext context) {
    final sites = SiteStore.instance;
    final push = PushNotifications.instance;
    final telemetry = AppTelemetry.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([sites, push, telemetry]),
      builder: (context, _) => LbSettingsPage(
        title: 'Settings',
        backLabel: 'Links',
        children: [
          const LbGroupLabel('Browsing'),
          LbGroup(
            children: [
              LbRow(
                icon: Icons.shield_outlined,
                title: 'Privacy and security',
                subtitle: 'Ad blocking, cookie protection and redirect rules',
                autofocus: true,
                onTap: () => _open(context, const PrivacyScreen()),
              ),
              LbRow(
                icon: Icons.cookie_outlined,
                title: 'Cookies and site data',
                subtitle: 'Manage website storage and sign-in sessions',
                onTap: () =>
                    _open(context, const CookiesScreen(backLabel: 'Settings')),
              ),
            ],
          ),
          if (push.isAvailable) ...[
            const LbGroupLabel('Notifications'),
            LbGroup(
              children: [
                LbSwitchRow(
                  icon: Icons.notifications_outlined,
                  title: 'Push notifications',
                  value: push.enabled,
                  onChanged: push.setEnabled,
                ),
                LbRow(
                  icon: Icons.inbox_outlined,
                  title: 'Notification inbox',
                  onTap: () => _open(
                    context,
                    const NotificationsScreen(backLabel: 'Settings'),
                  ),
                ),
              ],
            ),
          ],
          if (AppDevice.isTv) ...[
            const LbGroupLabel('Devices'),
            LbGroup(
              children: [
                LbRow(
                  icon: Icons.qr_code_rounded,
                  title: 'Receive a link from your phone',
                  subtitle: 'Pair using a QR code on your TV',
                  onTap: () => showTvLinkReceiver(context, onOpen: onOpenLink),
                ),
              ],
            ),
          ],
          const LbGroupLabel('Your data'),
          LbGroup(
            children: [
              LbRow(
                icon: Icons.file_copy_outlined,
                title: 'Back up links',
                subtitle: 'Export or import links, folders and pins',
                onTap: () => _open(context, const LinkBackupScreen()),
              ),
              LbRow(
                icon: Icons.history_rounded,
                title: 'Clear "Recently opened"',
                trailing: LbRowTrailing.none,
                onTap: sites.recent().isEmpty
                    ? null
                    : () async {
                        await sites.clearHistory();
                        if (context.mounted) {
                          _showMessage(context, 'History cleared');
                        }
                      },
              ),
            ],
          ),
          const LbGroupLabel('About'),
          if (telemetry.available) ...[
            LbGroup(
              children: [
                LbSwitchRow(
                  icon: Icons.insights_outlined,
                  title: 'Usage analytics',
                  subtitle:
                      'Share app activity with Google Analytics. Saved links are excluded.',
                  value: telemetry.analyticsEnabled,
                  onChanged: telemetry.changing
                      ? null
                      : (enabled) async {
                          final ok = await telemetry.setAnalytics(enabled);
                          if (!ok && context.mounted) {
                            _showMessage(context, 'Could not update analytics');
                          }
                        },
                ),
                LbSwitchRow(
                  icon: Icons.bug_report_outlined,
                  title: 'Crash reports',
                  subtitle:
                      'Share crash diagnostics with Firebase Crashlytics.',
                  value: telemetry.crashEnabled,
                  onChanged: telemetry.changing
                      ? null
                      : (enabled) async {
                          final ok = await telemetry.setCrashReports(enabled);
                          if (!ok && context.mounted) {
                            _showMessage(
                              context,
                              'Could not update crash reporting',
                            );
                          }
                        },
                ),
              ],
            ),
            const SizedBox(height: LbSpace.sm),
          ],
          LbGroup(
            children: [
              LbRow(
                icon: Icons.description_outlined,
                title: 'Open-source licenses',
                onTap: () => showLicensePage(
                  context: context,
                  applicationName: 'LinkBank',
                ),
              ),
            ],
          ),
          const LbGroupLabel('Reset'),
          LbGroup(
            children: [
              LbRow(
                title: 'Erase all links and site data',
                icon: Icons.delete_outline_rounded,
                danger: true,
                onTap: () => _eraseAll(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
