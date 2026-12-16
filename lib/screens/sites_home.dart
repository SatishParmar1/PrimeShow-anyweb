import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/app_config.dart';
import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/android_entry_points.dart';
import '../services/app_telemetry.dart';
import '../services/first_run.dart';
import '../services/privacy_store.dart';
import '../services/push/push_notifications.dart';
import '../services/site_data.dart';
import '../services/site_icons.dart';
import '../services/site_store.dart';
import '../services/tour_runner.dart';
import '../utils/app_device.dart';
import '../utils/link_handler.dart';
import '../utils/when.dart';
import '../widgets/site_card.dart';
import '../widgets/site_dialogs.dart';
import 'notifications_screen.dart';
import 'pin_order_screen.dart';
import 'settings_screen.dart';
import 'web_shell.dart';

/// The Lobby: the user's saved websites (stored on the device).
/// Tap a row to open it; ⋮ → Update / Delete; "Add link" to add one.
class SitesHome extends StatefulWidget {
  const SitesHome({super.key, this.initialUrl});

  /// primeshows.org link the app was opened with (deep link).
  final String? initialUrl;

  @override
  State<SitesHome> createState() => _SitesHomeState();
}

class _SitesHomeState extends State<SitesHome> with WidgetsBindingObserver {
  final SiteStore _store = SiteStore.instance;
  final TextEditingController _search = TextEditingController();
  StreamSubscription<Uri>? _linkSub;
  bool _skipInitialLink = false;
  int _openRequest = 0;
  bool _waitingToOpenSite = false;
  bool _handlingAndroidEntries = false;
  bool _editingLink = false;
  DateTime? _lastBackPress;
  String _query = '';

  /// The folder chip chosen; null is "All".
  String? _folder;

  // Showcase tour: one for the empty Lobby, one once it has links.
  static const String _tourScope = 'lobby';
  final TourRunner _tour = TourRunner(_tourScope);
  final GlobalKey _tourAdd = GlobalKey(debugLabel: 'tour add');
  final GlobalKey _tourSearch = GlobalKey(debugLabel: 'tour search');
  final GlobalKey _tourFirst = GlobalKey(debugLabel: 'tour first link');
  final GlobalKey _tourAddMore = GlobalKey(debugLabel: 'tour add more');

  bool get _isTv => AppDevice.isTv;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _skipInitialLink = widget.initialUrl != null;
    _start();
  }

  /// "Delete cookies when the app closes".
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.detached &&
        PrivacyStore.instance.clearCookiesOnClose) {
      SiteData.clearAll();
    }
  }

  Future<void> _start() async {
    await _store.load();
    if (!mounted) return;
    // Private sessions left open when the app last closed.
    for (final s in _store.sites) {
      if (!PrivacyStore.instance.settingsFor(s).keepSignedIn) {
        unawaited(SiteData.clearSite(s));
      }
    }
    _fetchLogos();
    _store.addListener(_fetchLogos);
    final entries = AndroidEntryPoints.instance;
    entries.addListener(_handleAndroidEntries);
    final initial = widget.initialUrl;
    if (entries.hasEntries) {
      unawaited(_handleAndroidEntries());
    } else if (initial != null) {
      _openUrl(initial);
    } else {
      _maybeTour();
    }
    _listenForDeepLinks();
  }

  Future<void> _handleAndroidEntries() async {
    if (_handlingAndroidEntries || _editingLink || !mounted) return;
    _handlingAndroidEntries = true;
    final entries = AndroidEntryPoints.instance;
    try {
      while (mounted) {
        final entry = entries.takeNext();
        if (entry == null) break;
        switch (entry.type) {
          case 'shortcut':
            _tour.dismiss();
            final site = _store.byId(entry.value);
            if (site == null) {
              _snack('This shortcut no longer has a saved link');
            } else {
              unawaited(_openSite(site));
            }
          case 'share':
            final url = AndroidEntryPoints.sharedUrl(entry.value);
            if (url == null) {
              _snack('No web address found in the shared text');
              continue;
            }
            // Cancel any shortcut launch still waiting for cookie cleanup.
            if (_waitingToOpenSite) {
              _openRequest++;
              _waitingToOpenSite = false;
            }
            _tour.dismiss();
            final saved = await _showLinkEditor(initialUrl: url);
            if (saved) _snack('Link added');
        }
      }
    } finally {
      _handlingAndroidEntries = false;
    }
  }

  /// Reads the logo of each link that doesn't have one yet (new links, and
  /// links whose address changed).
  void _fetchLogos() {
    for (final site in _store.sites) {
      SiteIcons.instance.ensure(site);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store.removeListener(_fetchLogos);
    AndroidEntryPoints.instance.removeListener(_handleAndroidEntries);
    _tour.dispose();
    _linkSub?.cancel();
    PushNotifications.instance.detachOpener(_openUrl);
    _search.dispose();
    super.dispose();
  }

  /// Shows the tour that fits the Lobby right now, if it hasn't been seen.
  void _maybeTour() {
    if (!mounted || !_store.isLoaded) return;
    if (ModalRoute.of(context)?.isCurrent == false) return;
    if (_store.sites.isEmpty) {
      _tour.start(FirstRun.lobbyEmptyTour, [_tourAdd]);
    } else if (_query.isEmpty) {
      _tour.start(
        FirstRun.lobbyTour,
        _isTv
            ? [_tourFirst, _tourAddMore]
            : [_tourSearch, _tourFirst, _tourAddMore],
      );
    }
  }

  /// The first link of the list or grid is a step of the tour.
  Widget _withFirstLinkTour(
    int index, {
    required int total,
    required String body,
    required Widget child,
  }) {
    if (index != 0) return child;
    return _tourStep(
      key: _tourFirst,
      step: total == 3 ? 2 : 1,
      total: total,
      title: 'Open a link',
      body: body,
      child: child,
    );
  }

  Widget _tourStep({
    required GlobalKey key,
    required int step,
    required int total,
    required String title,
    required String body,
    required Widget child,
    double radius = LbRadius.lg,
  }) {
    return LbTourStep(
      showcaseKey: key,
      scope: _tour.scope,
      title: title,
      body: body,
      step: step,
      total: total,
      radius: radius,
      child: child,
    );
  }

  // ---------------------------------------------------------------------------
  // Deep links (primeshows.org/… or primeshows://…)
  // ---------------------------------------------------------------------------

  void _listenForDeepLinks() {
    // Notification taps open their page the same way as other links.
    PushNotifications.instance.attachOpener(_openUrl);
    final isMobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    if (!isMobile) return;
    try {
      _linkSub = AppLinks().uriLinkStream.listen((uri) {
        final url = LinkHandler.deepLinkToUrl(uri);
        if (url == null) return;
        // app_links may re-emit the link the app was started with.
        if (_skipInitialLink && url == widget.initialUrl) {
          _skipInitialLink = false;
          return;
        }
        _skipInitialLink = false;
        _openUrl(url);
      }, onError: (Object e) => debugPrint('Deep link error: $e'));
    } catch (e) {
      debugPrint('Deep links unavailable: $e');
    }
  }

  /// Opens [url] in the saved site it belongs to (or Primeshows).
  void _openUrl(String url) {
    final uri = Uri.tryParse(url);
    final host = uri?.host ?? '';
    final site =
        _store.siteForHost(host) ??
        (AppConfig.isAllowedHost(host) ? SiteStore.defaultSite : null);
    if (site != null) {
      _openSite(site, initialUrl: url);
    } else if (uri != null && uri.host.isNotEmpty) {
      // A notification link to a site that isn't saved: opened inside the
      // app all the same, with an offer to add it.
      final home = SiteStore.normalizeUrl(uri.origin) ?? uri.origin;
      _openSite(
        SavedSite.unsaved(url: home, name: SiteStore.defaultNameFor(home)),
        initialUrl: url,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _openSite(
    SavedSite site, {
    String? initialUrl,
    List<String>? groupSiteIds,
  }) async {
    final request = ++_openRequest;
    _waitingToOpenSite = true;
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    await SiteData.waitForCleanup();
    if (!mounted || request != _openRequest) return;
    _waitingToOpenSite = false;
    AppTelemetry.instance.log(UsageEvent.linkOpened);
    final groupExit = groupSiteIds == null ? null : Completer<void>();
    await navigator.push(
      linkBankRoute<void>(
        context,
        WebShell(
          site: site,
          initialUrl: initialUrl,
          groupSiteIds: groupSiteIds,
          onGroupExit: groupExit?.complete,
        ),
      ),
    );
    if (groupExit != null) await groupExit.future;
    if (!mounted || request != _openRequest) return;
    // Back on this screen: restore its look (a site may have gone fullscreen).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(LbTheme.pageOverlay);
    _maybeTour();
    // After the user has watched something: ask once for notifications.
    unawaited(PushNotifications.instance.maybeAskPermission());
  }

  void _openFolder(String folder) {
    final sites = _store.sites.where((site) => site.folder == folder).toList();
    if (sites.length < 2) return;
    _openSite(sites.first, groupSiteIds: [for (final site in sites) site.id]);
  }

  Future<void> _add() async {
    final saved = await _showLinkEditor();
    if (saved) _snack('Link added');
    _maybeTour();
  }

  String? _searchAddress(String value) {
    if (value.length > 4096) return null;
    final url = SiteStore.normalizeUrl(value);
    if (url == null || Uri.parse(url).authority.contains('@')) return null;
    return url;
  }

  Future<void> _useSearchAddress(String url) async {
    FocusScope.of(context).unfocus();
    final site = _store.siteForUrl(url);
    if (site != null) {
      unawaited(_openSite(site));
      return;
    }
    final saved = await _showLinkEditor(initialUrl: url);
    if (!saved || !mounted) return;
    _search.clear();
    setState(() {
      _query = '';
      _folder = null;
    });
    _snack('Link added');
  }

  Widget _searchAddressAction(String url, SavedSite? site) => LbGroup(
    children: [
      LbRow(
        icon: site == null ? Icons.add_link_rounded : Icons.open_in_new_rounded,
        title: site == null ? 'Add this link' : 'Open ${site.name}',
        subtitle: displayUrl(url),
        onTap: () => _useSearchAddress(url),
      ),
    ],
  );

  void _reorderPins() => Navigator.of(
    context,
  ).push(linkBankRoute<void>(context, PinOrderScreen(store: _store)));

  Future<void> _copySearchLink(SavedSite site) async {
    try {
      await Clipboard.setData(ClipboardData(text: site.url));
      _snack('Link copied');
    } on PlatformException {
      _snack('Could not copy the link');
    }
  }

  Future<void> _edit(SavedSite site) async {
    final saved = await _showLinkEditor(existing: site);
    if (saved) _snack('Link updated');
  }

  Future<bool> _showLinkEditor({
    SavedSite? existing,
    String? initialUrl,
  }) async {
    if (_editingLink || !mounted) return false;
    _editingLink = true;
    try {
      return await showSiteEditor(
        context,
        store: _store,
        existing: existing,
        initialUrl: initialUrl,
      );
    } finally {
      _editingLink = false;
      if (AndroidEntryPoints.instance.hasEntries) {
        unawaited(_handleAndroidEntries());
      }
    }
  }

  Future<void> _delete(SavedSite site) async {
    final ok = await confirmDeleteSite(context, site);
    if (!ok) return;
    await _store.remove(site.id);
    if (!mounted) return;
    if (_folder != null && !_store.folders.contains(_folder)) {
      setState(() => _folder = null);
    }
    _snack('"${site.name}" deleted');
  }

  Future<void> _togglePin(SavedSite site) async {
    await _store.setPinned(site.id, !site.pinned);
    _snack(site.pinned ? '"${site.name}" unpinned' : '"${site.name}" pinned');
  }

  void _options(SavedSite site) => showLinkOptions(
    context,
    site: site,
    onTogglePin: () => _togglePin(site),
    onEdit: () => _edit(site),
    onDelete: () => _delete(site),
  );

  Future<void> _openSettings() async {
    AppTelemetry.instance.log(UsageEvent.settingsOpened);
    await Navigator.push(
      context,
      linkBankRoute<void>(context, SettingsScreen(onOpenLink: _openUrl)),
    );
    if (mounted && _folder != null && !_store.folders.contains(_folder)) {
      setState(() => _folder = null);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  void _onBack() {
    // Back closes the tour first.
    if (_tour.isRunning) {
      _tour.dismiss();
      return;
    }
    if (_query.isNotEmpty) {
      _search.clear();
      setState(() => _query = '');
      return;
    }
    if (_folder != null) {
      setState(() => _folder = null);
      return;
    }
    final now = DateTime.now();
    if (_lastBackPress == null ||
        now.difference(_lastBackPress!) > const Duration(seconds: 2)) {
      _lastBackPress = now;
      _snack('Press back again to exit');
      return;
    }
    SystemNavigator.pop();
  }

  List<SavedSite> _filtered(List<SavedSite> sites) {
    final q = _query.trim().toLowerCase();
    return [
      for (final s in sites)
        if ((_folder == null || s.folder == _folder) &&
            (q.isEmpty ||
                s.name.toLowerCase().contains(q) ||
                s.url.toLowerCase().contains(q) ||
                (s.folder?.toLowerCase().contains(q) ?? false)))
          s,
    ];
  }

  /// "TV subtitle": how the link opens, else its address.
  String? _tvSubtitle(SavedSite s) {
    final settings = PrivacyStore.instance.settingsFor(s);
    if (!settings.keepSignedIn) return 'Private session';
    if (settings.desktopSite) return 'Desktop site';
    return null;
  }

  Widget _addLinkButton({bool autofocus = false}) => FilledButton.icon(
    autofocus: autofocus,
    onPressed: _add,
    style: _isTv
        ? null
        : FilledButton.styleFrom(
            backgroundColor: LbColors.plum,
            elevation: 0,
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(LbRadius.lg),
            ),
          ),
    icon: Icon(Icons.add_rounded, size: _isTv ? null : 20),
    label: const Text('Add link'),
  );

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final pad = _isTv ? LbSpace.tvPage : LbSpace.page;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _onBack();
      },
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: _isTv ? 84 : 52,
          titleSpacing: pad,
          title: LbWordmark(fontSize: _isTv ? 26 : 22),
          actions: [
            ListenableBuilder(
              listenable: PushNotifications.instance,
              builder: (context, _) {
                final push = PushNotifications.instance;
                // Only read the inbox once push is running.
                if (!push.isAvailable) return const SizedBox.shrink();
                return ListenableBuilder(
                  listenable: push.inbox,
                  builder: (context, _) {
                    final unread = push.inbox.unreadCount;
                    return IconButton(
                      tooltip: unread == 0
                          ? 'Notifications'
                          : 'Notifications, $unread unread',
                      iconSize: _isTv ? 32 : 24,
                      onPressed: () => Navigator.push(
                        context,
                        linkBankRoute<void>(
                          context,
                          const NotificationsScreen(),
                        ),
                      ),
                      icon: Badge(
                        isLabelVisible: unread > 0,
                        label: Text(unread > 99 ? '99+' : '$unread'),
                        backgroundColor: LbColors.danger,
                        child: const Icon(Icons.notifications_none_rounded),
                      ),
                    );
                  },
                );
              },
            ),
            IconButton(
              tooltip: 'Settings',
              iconSize: _isTv ? 32 : 24,
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
            SizedBox(width: pad - LbSpace.xs),
          ],
        ),
        // Hidden while the list is empty: the empty state has its own
        // "Add link" button, and a screen gets one primary action.
        floatingActionButton: _isTv
            ? null
            : ListenableBuilder(
                listenable: _store,
                builder: (context, _) => _store.sites.isEmpty
                    ? const SizedBox.shrink()
                    : _tourStep(
                        key: _tourAddMore,
                        step: 3,
                        total: 3,
                        title: 'Add more links',
                        body: 'Save another link whenever you like.',
                        radius: LbRadius.lg,
                        child: _addLinkButton(),
                      ),
              ),
        body: ListenableBuilder(
          listenable: Listenable.merge([_store, PrivacyStore.instance]),
          builder: (context, _) {
            if (!_store.isLoaded) {
              return const Center(child: CircularProgressIndicator());
            }
            final sites = _store.sites;
            if (sites.isEmpty) return _buildEmpty();
            return _isTv ? _buildTvGrid(sites, pad) : _buildList(sites, pad);
          },
        ),
      ),
    );
  }

  static const double _maxListWidth = 760;

  Widget _buildList(List<SavedSite> sites, double pad) {
    final shown = _filtered(sites);
    final address = _searchAddress(_query);
    final exact = address == null ? null : _store.siteForUrl(address);
    if (exact != null && !shown.contains(exact)) shown.insert(0, exact);
    final folders = _store.folders;
    final browsing = _query.trim().isEmpty && _folder == null;
    final pinned = browsing ? _store.pinned : const <SavedSite>[];
    final recent = browsing ? _store.recent() : const <SavedSite>[];
    final now = DateTime.now();
    // On a tablet the list stays a readable width, centred, like the
    // settings screens; the scroll area still spans the whole screen.
    final width = MediaQuery.sizeOf(context).width;
    final side = width > _maxListWidth + 2 * pad
        ? (width - _maxListWidth) / 2
        : pad;
    return ListView(
      padding: EdgeInsets.fromLTRB(side, LbSpace.xxs, side, 112),
      children: [
        _tourStep(
          key: _tourSearch,
          step: 1,
          total: 3,
          title: 'Find a link',
          body: 'Search your links by name or by address.',
          child: _SearchField(
            controller: _search,
            hint:
                'Search ${sites.length} ${sites.length == 1 ? 'link' : 'links'}',
            onChanged: (v) => setState(() => _query = v),
            onSubmitted: (value) {
              final url = _searchAddress(value);
              if (url != null) _useSearchAddress(url);
            },
          ),
        ),
        if (address != null) ...[
          const SizedBox(height: LbSpace.sm),
          _searchAddressAction(address, exact),
        ],
        if (folders.isNotEmpty) ...[
          const SizedBox(height: LbSpace.sm),
          _FolderChips(
            folders: folders,
            counts: {
              for (final f in folders)
                f: sites.where((s) => s.folder == f).length,
            },
            total: sites.length,
            selected: _folder,
            onSelect: (f) => setState(() => _folder = f),
          ),
        ],
        if (pinned.isNotEmpty) ...[
          const SizedBox(height: LbSpace.section),
          LbSectionHeader(
            title: 'Pinned',
            actionLabel: pinned.length > 1 ? 'Reorder' : null,
            onAction: _reorderPins,
          ),
          const SizedBox(height: LbSpace.sm),
          LayoutBuilder(
            builder: (context, c) {
              final columns = (c.maxWidth / 92).floor().clamp(4, 8);
              // Icon, gap and one line of name, at the reader's text size.
              final style = LbType.caption;
              final line =
                  MediaQuery.textScalerOf(context).scale(style.fontSize!) *
                  (style.height ?? 1.3);
              return GridView(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  mainAxisSpacing: LbSpace.xs,
                  crossAxisSpacing: LbSpace.xxs,
                  mainAxisExtent: PinnedTile.iconSize + 6 + line + LbSpace.md,
                ),
                children: [
                  for (final s in pinned)
                    PinnedTile(
                      key: ValueKey('pin-${s.id}'),
                      site: s,
                      onOpen: () => _openSite(s),
                      onOptions: () => _options(s),
                    ),
                ],
              );
            },
          ),
        ],
        if (recent.isNotEmpty) ...[
          const SizedBox(height: LbSpace.section),
          const LbSectionHeader(title: 'Recently opened'),
          const SizedBox(height: LbSpace.sm),
          LbGroup(
            children: [
              for (final s in recent)
                SiteRow(
                  key: ValueKey('recent-${s.id}'),
                  site: s,
                  subtitle:
                      '${s.domain} · ${whenOpened(s.lastOpened!, now: now)}',
                  onOpen: () => _openSite(s),
                  onEdit: () => _edit(s),
                  onDelete: () => _delete(s),
                  onTogglePin: () => _togglePin(s),
                ),
            ],
          ),
        ],
        const SizedBox(height: LbSpace.section),
        LbSectionHeader(
          title: _folder ?? (_query.trim().isEmpty ? 'All links' : 'Results'),
          actionLabel:
              _folder != null && _query.trim().isEmpty && shown.length > 1
              ? 'Open as tabs'
              : null,
          onAction: _folder == null ? null : () => _openFolder(_folder!),
        ),
        const SizedBox(height: LbSpace.sm),
        if (shown.isEmpty && address == null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: LbSpace.lg),
            child: Text(
              _query.trim().isEmpty
                  ? 'No links in this folder.'
                  : 'No links match "${_query.trim()}".',
              textAlign: TextAlign.center,
              style: LbType.body.copyWith(color: LbColors.textSecondary),
            ),
          )
        else if (shown.isNotEmpty)
          LbGroup(
            children: [
              for (final (i, site) in shown.indexed)
                _withFirstLinkTour(
                  i,
                  total: 3,
                  body:
                      'Tap a link to open it. Use the three-dot button to pin, update or delete it.',
                  child: SiteRow(
                    key: ValueKey(site.id),
                    site: site,
                    subtitle: _folder == null && site.folder != null
                        ? '${displayUrl(site.url)} · ${site.folder}'
                        : null,
                    onOpen: () => _openSite(site),
                    onEdit: () => _edit(site),
                    onCopy: _query.trim().isEmpty
                        ? null
                        : () => _copySearchLink(site),
                    onDelete: () => _delete(site),
                    onTogglePin: () => _togglePin(site),
                  ),
                ),
            ],
          ),
        const SizedBox(height: LbSpace.sm),
        const _StorageNote(),
      ],
    );
  }

  /// TV: rows of tiles – Pinned, then each folder, then the other links –
  /// with an "Add link" tile at the end (no floating button there).
  Widget _buildTvGrid(List<SavedSite> sites, double pad) {
    final pinned = _store.pinned;
    final folders = _store.folders;
    final sections = <(String, List<SavedSite>)>[
      if (pinned.isNotEmpty) ('Pinned', pinned),
      for (final f in folders)
        (
          f,
          [
            for (final s in sites)
              if (s.folder == f) s,
          ],
        ),
    ];
    final rest = [
      for (final s in sites)
        if (s.folder == null && (!s.pinned || sections.isEmpty)) s,
    ];
    sections.add((sections.isEmpty ? 'Your links' : 'Other links', rest));

    var first = true;
    final slivers = <Widget>[];
    for (final (si, (title, list)) in sections.indexed) {
      final last = si == sections.length - 1;
      if (list.isEmpty && !last) continue;
      slivers.add(
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            pad,
            si == 0 ? LbSpace.xs : LbSpace.lg,
            pad,
            LbSpace.xs,
          ),
          sliver: SliverToBoxAdapter(
            child: LbSectionHeader(
              title: title,
              actionLabel: si == 0 && pinned.length > 1
                  ? 'Reorder'
                  : list.length > 1 && list.every((s) => s.folder == title)
                  ? 'Open as tabs'
                  : null,
              onAction: si == 0 && pinned.isNotEmpty
                  ? _reorderPins
                  : () => _openFolder(title),
            ),
          ),
        ),
      );
      final count = list.length + (last ? 1 : 0);
      final startsTour = first && list.isNotEmpty;
      if (list.isNotEmpty) first = false;
      slivers.add(
        SliverPadding(
          // Room around the tiles for the focus ring and scale.
          padding: EdgeInsets.fromLTRB(
            pad,
            LbSpace.xs,
            pad,
            last ? LbSpace.tvPage : LbSpace.xs,
          ),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisExtent: 128,
              mainAxisSpacing: LbSpace.md,
              crossAxisSpacing: LbSpace.md,
            ),
            delegate: SliverChildBuilderDelegate((context, i) {
              if (i >= list.length) {
                return _tourStep(
                  key: _tourAddMore,
                  step: 2,
                  total: 2,
                  title: 'Add more links',
                  body: 'Choose this tile to add another link.',
                  child: AddSiteCard(onTap: _add, autofocus: sites.isEmpty),
                );
              }
              final site = list[i];
              final tile = SiteTvTile(
                key: ValueKey('$title-${site.id}'),
                site: site,
                subtitle: _tvSubtitle(site),
                autofocus: startsTour && i == 0,
                onOpen: () => _openSite(site),
                onEdit: () => _edit(site),
                onDelete: () => _delete(site),
                onTogglePin: () => _togglePin(site),
              );
              return startsTour
                  ? _withFirstLinkTour(
                      i,
                      total: 2,
                      body:
                          'Press OK to open a link. Move right to the three-dot '
                          'button to pin, update or delete it.',
                      child: tile,
                    )
                  : tile;
            }, childCount: count),
          ),
        ),
      );
    }
    return CustomScrollView(slivers: slivers);
  }

  Widget _buildEmpty() {
    final address = _searchAddress(_query);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(LbSpace.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LbStateIcon(icon: Icons.link_rounded),
            const SizedBox(height: LbSpace.xl),
            Text('No links yet', style: LbType.stateTitle),
            const SizedBox(height: LbSpace.xs),
            Text(
              'Add a link to open its website here like an app.',
              textAlign: TextAlign.center,
              style: LbType.body.copyWith(color: LbColors.textSecondary),
            ),
            const SizedBox(height: LbSpace.xl),
            if (!_isTv) ...[
              _SearchField(
                controller: _search,
                hint: 'Paste a web address',
                onChanged: (value) => setState(() => _query = value),
                onSubmitted: (value) {
                  final url = _searchAddress(value);
                  if (url != null) _useSearchAddress(url);
                },
              ),
              if (address != null) ...[
                const SizedBox(height: LbSpace.sm),
                _searchAddressAction(address, null),
              ],
              const SizedBox(height: LbSpace.md),
            ],
            _tourStep(
              key: _tourAdd,
              step: 1,
              total: 1,
              title: 'Add your first link',
              body: _isTv
                  ? "Type a website's address. It opens full screen here, "
                        'like an app.'
                  : "Type or paste a website's address. It opens full "
                        'screen here, like an app.',
              radius: _isTv ? LbRadius.md : LbRadius.lg,
              child: _addLinkButton(autofocus: true),
            ),
          ],
        ),
      ),
    );
  }
}

/// "All 14 · Work 5 · Bills 3": the folder chips under the search field.
class _FolderChips extends StatelessWidget {
  const _FolderChips({
    required this.folders,
    required this.counts,
    required this.total,
    required this.selected,
    required this.onSelect,
  });

  final List<String> folders;
  final Map<String, int> counts;
  final int total;
  final String? selected;
  final ValueChanged<String?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, int n, String? value) {
      final on = selected == value;
      return Padding(
        padding: const EdgeInsets.only(right: LbSpace.xs),
        child: Semantics(
          button: true,
          selected: on,
          label: '$label, $n ${n == 1 ? 'link' : 'links'}',
          excludeSemantics: true,
          child: Material(
            color: on ? LbColors.violet : LbColors.card,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onSelect(value),
              child: Container(
                constraints: const BoxConstraints(minHeight: LbSize.touch),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: LbType.chip.copyWith(
                        color: on ? LbColors.cream : LbColors.text,
                        fontWeight: on ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '$n',
                      style: LbType.chip.copyWith(
                        color: on ? LbColors.rose : LbColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: LbSize.touch,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip('All', total, null),
          for (final f in folders) chip(f, counts[f] ?? 0, f),
        ],
      ),
    );
  }
}

/// White rounded search field at the top of the Lobby.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LbSize.search,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textInputAction: TextInputAction.search,
        style: LbType.input,
        decoration: InputDecoration(
          hintText: hint,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 12),
          prefixIcon: const Icon(Icons.search_rounded, size: 20),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(LbRadius.lg),
            borderSide: BorderSide.none,
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(LbRadius.lg),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(LbRadius.lg),
            borderSide: const BorderSide(color: LbColors.mauve, width: 1.5),
          ),
        ),
      ),
    );
  }
}

/// "Saved on this device." under the list.
class _StorageNote extends StatelessWidget {
  const _StorageNote();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: LbSpace.xxs),
      child: Row(
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 14,
            color: LbColors.textMuted,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'Saved on this device. Never synced.',
              style: LbType.caption,
            ),
          ),
        ],
      ),
    );
  }
}
