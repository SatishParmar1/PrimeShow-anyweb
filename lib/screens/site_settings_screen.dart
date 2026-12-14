import 'package:flutter/material.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/privacy_store.dart';
import '../services/site_data.dart';
import '../widgets/redirect_rules.dart';
import '../widgets/site_card.dart';
import 'cookies_screen.dart';

/// One link's settings: cookies, sign-in, protection, redirect rules and
/// what the site may use. Changes apply to the open site straight away.
class SiteSettingsScreen extends StatefulWidget {
  const SiteSettingsScreen({super.key, required this.site});

  final SavedSite site;

  @override
  State<SiteSettingsScreen> createState() => _SiteSettingsScreenState();
}

class _SiteSettingsScreenState extends State<SiteSettingsScreen> {
  int? _cookieCount;

  SavedSite get _site => widget.site;

  @override
  void initState() {
    super.initState();
    _countCookies();
  }

  Future<void> _countCookies() async {
    final n = (await SiteData.cookiesOf(_site)).length;
    if (mounted) setState(() => _cookieCount = n);
  }

  Future<void> _deleteCookies() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete cookies for this site?'),
        content: Text("You'll be signed out of ${_site.name}. The link stays."),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await SiteData.clearSite(_site);
    await _countCookies();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Cookies deleted')));
  }

  @override
  Widget build(BuildContext context) {
    final store = PrivacyStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final s = store.settingsFor(_site);
        void save(dynamic next) => store.saveSettings(_site.id, next);
        final rules = s.rules.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));
        final count = _cookieCount;
        return LbSettingsPage(
          title: _site.name,
          subtitle:
              '${_site.domain} · ${_site.isSecure ? 'Secure' : 'Not secure'}',
          titleLeading: SiteAvatar(site: _site, size: LbSize.tileLarge),
          backLabel: 'Back to site',
          children: [
            const LbGroupLabel('Cookies and data'),
            LbGroup(
              children: [
                LbRow(
                  icon: Icons.cookie_outlined,
                  title: 'Cookies',
                  value: count == null ? '…' : '$count',
                  autofocus: true,
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            CookiesScreen(only: _site, backLabel: _site.name),
                      ),
                    );
                    _countCookies();
                  },
                ),
                LbSwitchRow(
                  icon: Icons.login_rounded,
                  title: 'Keep me signed in',
                  subtitle: s.keepSignedIn
                      ? null
                      : 'Private session: cookies are deleted when you leave',
                  value: s.keepSignedIn,
                  onChanged: (v) => save(s.copyWith(keepSignedIn: v)),
                ),
                LbRow(
                  title: 'Delete cookies for this site',
                  danger: true,
                  trailing: LbRowTrailing.none,
                  onTap: (count ?? 0) == 0 ? null : _deleteCookies,
                ),
              ],
            ),
            const LbGroupLabel('Protection'),
            LbGroup(
              children: [
                LbSwitchRow(
                  icon: Icons.shield_outlined,
                  title: 'Block ads and trackers',
                  subtitle: store.blockAds
                      ? null
                      : 'Turned off for every link in Privacy',
                  value: s.blockAds && store.blockAds,
                  onChanged: store.blockAds
                      ? (v) => save(s.copyWith(blockAds: v))
                      : null,
                ),
                LbSwitchRow(
                  icon: Icons.desktop_windows_outlined,
                  title: 'Desktop site',
                  value: s.desktopSite,
                  onChanged: (v) => save(s.copyWith(desktopSite: v)),
                ),
              ],
            ),
            const LbGroupLabel('Redirects'),
            LbGroup(
              children: [
                LbSwitchRow(
                  icon: Icons.alt_route_rounded,
                  title: 'Block redirects to other sites',
                  subtitle: store.blockedRedirects(siteId: _site.id) > 0
                      ? '${store.blockedRedirects(siteId: _site.id)} stopped '
                            'in the last 30 days'
                      : null,
                  value: s.blockRedirects,
                  onChanged: (v) => save(s.copyWith(blockRedirects: v)),
                ),
                for (final r in rules)
                  RuleRow(
                    host: r.key,
                    allowed: r.value,
                    onTap: () => editRule(context, _site, host: r.key),
                  ),
                LbRow(
                  icon: Icons.add_rounded,
                  iconColor: LbColors.mauve,
                  title: 'Add a rule',
                  trailing: LbRowTrailing.none,
                  onTap: () => editRule(context, _site),
                ),
              ],
            ),
            const LbGroupLabel('Permissions'),
            const LbGroup(
              children: [
                LbRow(
                  icon: Icons.web_asset_off_outlined,
                  title: 'Pop-ups',
                  value: 'Blocked',
                ),
                LbRow(
                  icon: Icons.location_on_outlined,
                  title: 'Location',
                  value: 'Blocked',
                ),
                LbRow(
                  icon: Icons.videocam_outlined,
                  title: 'Camera and microphone',
                  value: 'Blocked',
                ),
              ],
            ),
            const SizedBox(height: LbSpace.xs),
            Text(
              'Websites opened here can never use your location, camera or '
              'microphone. Pop-ups a page opens by itself are stopped.',
              style: LbType.caption,
            ),
          ],
        );
      },
    );
  }
}
