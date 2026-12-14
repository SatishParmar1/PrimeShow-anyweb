import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/privacy_store.dart';
import '../services/site_data.dart';
import '../services/site_store.dart';
import '../widgets/redirect_rules.dart';
import '../widgets/site_card.dart';
import 'cookies_screen.dart';

/// Privacy and security for the whole app.
class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  Future<void> _eraseAll(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase all links and site data?'),
        content: const Text(
          'Every link, folder and setting, and every website\'s cookies '
          'and data are deleted from this device. This can\'t be undone.',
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
    if (ok != true || !context.mounted) return;
    await SiteStore.instance.removeAll();
    await PrivacyStore.instance.eraseAll();
    await SiteData.clearAll();
    if (!context.mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(content: Text('All links and site data erased')),
      );
  }

  @override
  Widget build(BuildContext context) {
    final privacy = PrivacyStore.instance;
    final sites = SiteStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([privacy, sites]),
      builder: (context, _) {
        final stopped = privacy.blockedRedirects();
        final rules = privacy.ruleCount(sites.sites);
        return LbSettingsPage(
          title: 'Privacy and security',
          backLabel: 'Links',
          children: [
            const SizedBox(height: LbSpace.md),
            _Hero(stopped: stopped),
            const LbGroupLabel('While browsing'),
            LbGroup(
              children: [
                LbSwitchRow(
                  icon: Icons.shield_outlined,
                  title: 'Block ads and trackers',
                  subtitle: 'On every link, unless you turn it off for one',
                  value: privacy.blockAds,
                  onChanged: privacy.setBlockAds,
                  autofocus: true,
                ),
                LbSwitchRow(
                  icon: Icons.cookie_outlined,
                  title: 'Block third-party cookies',
                  subtitle: 'Some sign-ins and video players need them',
                  value: privacy.blockThirdPartyCookies,
                  onChanged: privacy.setBlockThirdPartyCookies,
                ),
                LbRow(
                  icon: Icons.alt_route_rounded,
                  title: 'Redirect rules',
                  value: '$rules ${rules == 1 ? 'rule' : 'rules'}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const RedirectRulesScreen(),
                    ),
                  ),
                ),
              ],
            ),
            const LbGroupLabel('Your data'),
            LbGroup(
              children: [
                LbRow(
                  icon: Icons.storage_rounded,
                  title: 'Cookies and site data',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const CookiesScreen(),
                    ),
                  ),
                ),
                LbRow(
                  icon: Icons.history_rounded,
                  title: 'Clear "Recently opened"',
                  trailing: LbRowTrailing.none,
                  onTap: sites.recent().isEmpty
                      ? null
                      : () async {
                          await sites.clearHistory();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              const SnackBar(content: Text('History cleared')),
                            );
                        },
                ),
              ],
            ),
            const SizedBox(height: LbSpace.lg),
            LbGroup(
              children: [
                LbRow(
                  title: 'Erase all links and site data',
                  danger: true,
                  centered: true,
                  onTap: () => _eraseAll(context),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// "Nothing leaves this device" on Midnight.
class _Hero extends StatelessWidget {
  const _Hero({required this.stopped});

  final int stopped;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(LbSpace.md),
      decoration: BoxDecoration(
        color: LbColors.midnight,
        borderRadius: BorderRadius.circular(LbRadius.xl),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: LbSize.tileMedium,
            height: LbSize.tileMedium,
            decoration: BoxDecoration(
              color: LbColors.plum,
              borderRadius: BorderRadius.circular(LbRadius.md),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              color: LbColors.cream,
            ),
          ),
          const SizedBox(width: LbSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Nothing leaves this device',
                  style: LbType.bodyStrong.copyWith(color: LbColors.cream),
                ),
                const SizedBox(height: 2),
                Text(
                  'No account, no sync, no analytics. '
                  '${stopped == 0 ? 'No redirects needed stopping' : '$stopped ${stopped == 1 ? 'redirect' : 'redirects'} stopped'} '
                  'in the last 30 days.',
                  style: LbType.caption.copyWith(
                    color: LbColors.onDarkSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Every link's redirect rules in one place.
class RedirectRulesScreen extends StatelessWidget {
  const RedirectRulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final privacy = PrivacyStore.instance;
    final sites = SiteStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([privacy, sites]),
      builder: (context, _) {
        final withRules = [
          for (final s in sites.sites)
            if (privacy.settingsFor(s).rules.isNotEmpty) s,
        ];
        return LbSettingsPage(
          title: 'Redirect rules',
          backLabel: 'Privacy',
          children: [
            const SizedBox(height: LbSpace.xs),
            Text(
              'When a site tries to send you to another site, it is stopped. '
              'Allowed sites open inside the link; blocked ones never open.',
              style: LbType.body.copyWith(color: LbColors.textSecondary),
            ),
            if (withRules.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: LbSpace.xxl),
                child: Column(
                  children: [
                    const LbStateIcon(icon: Icons.alt_route_rounded),
                    const SizedBox(height: LbSpace.md),
                    Text('No rules yet', style: LbType.stateTitle),
                    const SizedBox(height: LbSpace.xs),
                    Text(
                      'Choose "Always allow" when a link is stopped, or add a '
                      "rule in a link's site settings.",
                      textAlign: TextAlign.center,
                      style: LbType.body.copyWith(
                        color: LbColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            for (final s in withRules) ...[
              const SizedBox(height: LbSpace.xs),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  0,
                  LbSpace.md,
                  0,
                  LbSpace.xs,
                ),
                child: Row(
                  children: [
                    SiteAvatar(site: s, size: 24),
                    const SizedBox(width: LbSpace.xs),
                    Semantics(
                      header: true,
                      child: Text(s.name, style: LbType.label),
                    ),
                  ],
                ),
              ),
              LbGroup(
                children: [
                  for (final r
                      in (privacy.settingsFor(s).rules.entries.toList()
                        ..sort((a, b) => a.key.compareTo(b.key))))
                    RuleRow(
                      host: r.key,
                      allowed: r.value,
                      onTap: () => editRule(context, s, host: r.key),
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}
