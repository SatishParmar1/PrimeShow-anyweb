import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:shimmer/shimmer.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/privacy_store.dart';
import '../services/site_data.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';
import '../widgets/site_card.dart';

/// Cookies and site data: how many cookies each link keeps, each cookie
/// with when it ends, and ways to delete them. With [only], one link.
class CookiesScreen extends StatefulWidget {
  const CookiesScreen({super.key, this.only, this.backLabel = 'Privacy'});

  final SavedSite? only;
  final String backLabel;

  @override
  State<CookiesScreen> createState() => _CookiesScreenState();
}

class _CookiesScreenState extends State<CookiesScreen> {
  final TextEditingController _search = TextEditingController();
  Map<String, List<Cookie>>? _cookies;
  final Set<String> _open = {};
  String _query = '';

  List<SavedSite> get _sites =>
      widget.only != null ? [widget.only!] : SiteStore.instance.sites;

  @override
  void initState() {
    super.initState();
    if (widget.only != null) _open.add(widget.only!.id);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final result = <String, List<Cookie>>{};
    for (final s in _sites) {
      result[s.id] = await SiteData.cookiesOf(s);
    }
    if (mounted) setState(() => _cookies = result);
  }

  int get _total => _cookies?.values.fold<int>(0, (n, l) => n + l.length) ?? 0;

  void _snack(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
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
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteAll() async {
    final one = widget.only;
    final ok = await _confirm(
      one == null ? 'Delete all cookies and site data?' : 'Delete cookies?',
      one == null
          ? "You'll be signed out of every website. Your links stay."
          : "You'll be signed out of ${one.name}. The link stays.",
      'Delete',
    );
    if (!ok) return;
    if (one == null) {
      await SiteData.clearAll();
    } else {
      await SiteData.clearSite(one);
    }
    await _load();
    if (mounted) {
      _snack(one == null ? 'Cookies and site data deleted' : 'Cookies deleted');
    }
  }

  Future<void> _deleteSite(SavedSite site) async {
    final ok = await _confirm(
      'Delete cookies for ${site.name}?',
      "You'll be signed out of this website. The link stays.",
      'Delete',
    );
    if (!ok) return;
    await SiteData.clearSite(site);
    await _load();
    if (mounted) _snack('Cookies for ${site.name} deleted');
  }

  Future<void> _deleteCookie(SavedSite site, Cookie c) async {
    await SiteData.deleteCookie(site, c);
    await _load();
    if (mounted) _snack('Cookie "${c.name}" deleted');
  }

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    final cookies = _cookies;
    final one = widget.only;
    final q = _query.trim().toLowerCase();
    final sites = [..._sites]
      ..sort(
        (a, b) => (cookies?[b.id]?.length ?? 0).compareTo(
          cookies?[a.id]?.length ?? 0,
        ),
      );
    final shown = [
      for (final s in sites)
        if (q.isEmpty ||
            s.name.toLowerCase().contains(q) ||
            s.domain.contains(q) ||
            (cookies?[s.id] ?? const []).any(
              (c) => c.name.toLowerCase().contains(q),
            ))
          s,
    ];

    return LbSettingsPage(
      title: one == null ? 'Cookies and site data' : 'Cookies',
      subtitle: one?.domain,
      backLabel: widget.backLabel,
      children: [
        const SizedBox(height: LbSpace.md),
        _Summary(
          total: _total,
          loading: cookies == null,
          sites: _sites,
          counts: {for (final s in _sites) s.id: cookies?[s.id]?.length ?? 0},
          single: one != null,
          onDeleteAll: _deleteAll,
        ),
        if (one == null && _sites.length > 3) ...[
          const SizedBox(height: LbSpace.md),
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _query = v),
            style: LbType.input,
            decoration: const InputDecoration(
              hintText: 'Search sites or cookies',
              prefixIcon: Icon(Icons.search_rounded, size: 20),
            ),
          ),
        ],
        if (one == null) const LbGroupLabel('Most cookies first'),
        if (one != null) const SizedBox(height: LbSpace.md),
        if (cookies == null)
          const _ListSkeleton()
        else if (_sites.isEmpty)
          _Note('No links yet, so no websites have stored anything.')
        else if (shown.isEmpty)
          _Note('Nothing matches "${_query.trim()}".')
        else
          LbGroup(
            children: [
              for (final s in shown)
                _SiteCookies(
                  site: s,
                  cookies: cookies[s.id] ?? const [],
                  open: _open.contains(s.id),
                  onToggle: () => setState(
                    () => _open.contains(s.id)
                        ? _open.remove(s.id)
                        : _open.add(s.id),
                  ),
                  onDeleteSite: one == null ? () => _deleteSite(s) : null,
                  onDeleteCookie: (c) => _deleteCookie(s, c),
                ),
            ],
          ),
        SizedBox(height: tv ? LbSpace.xl : LbSpace.sm),
        Row(
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 14,
              color: LbColors.textMuted,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Cookies stay on this device and are never synced.',
                style: LbType.caption,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: LbSpace.lg),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: LbType.body.copyWith(color: LbColors.textSecondary),
    ),
  );
}

/// The white card at the top: the count, a bar split by site, the
/// "delete when LinkBank closes" switch and Delete all.
class _Summary extends StatelessWidget {
  const _Summary({
    required this.total,
    required this.loading,
    required this.sites,
    required this.counts,
    required this.single,
    required this.onDeleteAll,
  });

  final int total;
  final bool loading;
  final List<SavedSite> sites;
  final Map<String, int> counts;
  final bool single;
  final VoidCallback onDeleteAll;

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    final withCookies = [
      for (final s in sites)
        if ((counts[s.id] ?? 0) > 0) s,
    ];
    return Container(
      padding: const EdgeInsets.all(LbSpace.md),
      decoration: BoxDecoration(
        color: LbColors.card,
        borderRadius: BorderRadius.circular(LbRadius.xl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                loading ? '–' : '$total',
                style: LbType.title.copyWith(fontSize: tv ? 48 : 34),
              ),
              const SizedBox(width: LbSpace.xs),
              Flexible(
                child: Text(
                  loading
                      ? 'Counting cookies…'
                      : single
                      ? (total == 1 ? 'cookie' : 'cookies')
                      : '${total == 1 ? 'cookie' : 'cookies'} · '
                            '${withCookies.length} of ${sites.length} '
                            '${sites.length == 1 ? 'site' : 'sites'}',
                  style: (tv ? LbType.body : LbType.caption).copyWith(
                    color: LbColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (!single && total > 0) ...[
            const SizedBox(height: LbSpace.sm),
            ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(LbRadius.pill),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: [
                      for (final (i, s) in withCookies.indexed) ...[
                        if (i > 0) const SizedBox(width: 2),
                        Expanded(
                          flex: counts[s.id]!,
                          child: ColoredBox(
                            color: LbSiteTile.colorFor(
                              s.domain,
                              isPrimeshows: s.isPrimeshows,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
          if (!single) ...[
            const SizedBox(height: LbSpace.xs),
            ListenableBuilder(
              listenable: PrivacyStore.instance,
              builder: (context, _) => Material(
                color: Colors.transparent,
                child: LbSwitchRow(
                  title: 'Delete cookies when the app closes',
                  subtitle: 'You sign in again each time you open a site.',
                  value: PrivacyStore.instance.clearCookiesOnClose,
                  onChanged: PrivacyStore.instance.setClearCookiesOnClose,
                ),
              ),
            ),
          ],
          const SizedBox(height: LbSpace.xs),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LbColors.dangerBg,
              foregroundColor: LbColors.danger,
            ),
            onPressed: loading ? null : onDeleteAll,
            child: Text(
              single
                  ? 'Delete cookies for this site'
                  : 'Delete all cookies and site data',
            ),
          ),
        ],
      ),
    );
  }
}

/// A link with its cookie count; opens to show each cookie.
class _SiteCookies extends StatelessWidget {
  const _SiteCookies({
    required this.site,
    required this.cookies,
    required this.open,
    required this.onToggle,
    required this.onDeleteSite,
    required this.onDeleteCookie,
  });

  final SavedSite site;
  final List<Cookie> cookies;
  final bool open;
  final VoidCallback onToggle;
  final VoidCallback? onDeleteSite;
  final ValueChanged<Cookie> onDeleteCookie;

  @override
  Widget build(BuildContext context) {
    final n = cookies.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: LbRow(
                title: site.name,
                subtitle: '$n ${n == 1 ? 'cookie' : 'cookies'}',
                leading: SiteAvatar(site: site, size: LbSize.tileSmall),
                trailing: LbRowTrailing.none,
                value: n == 0 ? null : (open ? 'Hide' : 'Show'),
                onTap: n == 0 ? null : onToggle,
              ),
            ),
            if (onDeleteSite != null && n > 0)
              IconButton(
                tooltip: 'Delete cookies for ${site.name}',
                onPressed: onDeleteSite,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: LbColors.danger,
                ),
              ),
            const SizedBox(width: LbSpace.xxs),
          ],
        ),
        if (open && n > 0)
          Container(
            margin: const EdgeInsets.fromLTRB(
              LbSpace.md + LbSize.tileSmall + LbSpace.sm,
              0,
              LbSpace.md,
              LbSpace.sm,
            ),
            decoration: BoxDecoration(
              color: LbColors.page,
              borderRadius: BorderRadius.circular(LbRadius.md),
            ),
            child: Column(
              children: [
                for (final (i, c) in cookies.indexed) ...[
                  if (i > 0) const Divider(height: 1, color: LbColors.hairline),
                  Padding(
                    padding: const EdgeInsets.only(left: LbSpace.sm),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                c.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: LbType.bodyStrong.copyWith(fontSize: 13),
                              ),
                              Text(SiteData.expiryOf(c), style: LbType.tiny),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete cookie ${c.name}',
                          onPressed: () => onDeleteCookie(c),
                          icon: const Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: LbColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// Grey rows at their final size while cookies are counted.
class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Shimmer.fromColors(
        baseColor: LbColors.segmentTrack,
        highlightColor: LbColors.card,
        enabled: !MediaQuery.disableAnimationsOf(context),
        child: Column(
          children: [
            for (var i = 0; i < 3; i++)
              Container(
                height: 56,
                margin: const EdgeInsets.only(bottom: 2),
                decoration: BoxDecoration(
                  color: LbColors.segmentTrack,
                  borderRadius: BorderRadius.circular(LbRadius.md),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
