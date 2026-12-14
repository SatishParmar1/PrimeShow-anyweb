import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';
import '../utils/link_handler.dart';
import '../widgets/site_card.dart';
import '../widgets/site_dialogs.dart';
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

class _SitesHomeState extends State<SitesHome> {
  final SiteStore _store = SiteStore();
  final TextEditingController _search = TextEditingController();
  StreamSubscription<Uri>? _linkSub;
  bool _skipInitialLink = false;
  DateTime? _lastBackPress;
  String _query = '';

  bool get _isTv => AppDevice.isTv;

  @override
  void initState() {
    super.initState();
    _skipInitialLink = widget.initialUrl != null;
    _start();
  }

  Future<void> _start() async {
    await _store.load();
    if (!mounted) return;
    final initial = widget.initialUrl;
    if (initial != null) _openUrl(initial);
    _listenForDeepLinks();
  }

  @override
  void dispose() {
    _linkSub?.cancel();
    _search.dispose();
    _store.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Deep links (primeshows.org/… or primeshows://…)
  // ---------------------------------------------------------------------------

  void _listenForDeepLinks() {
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
    final host = Uri.tryParse(url)?.host ?? '';
    final site = _store.siteForHost(host) ?? SiteStore.defaultSite;
    _openSite(site, initialUrl: url);
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _openSite(SavedSite site, {String? initialUrl}) async {
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => WebShell(site: site, initialUrl: initialUrl),
      ),
    );
    // Back on this screen: restore its look (a site may have gone fullscreen).
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(LbTheme.pageOverlay);
  }

  Future<void> _add() async {
    final saved = await showSiteEditor(context, store: _store);
    if (saved) _snack('Link added');
  }

  Future<void> _edit(SavedSite site) async {
    final saved = await showSiteEditor(context, store: _store, existing: site);
    if (saved) _snack('Link updated');
  }

  Future<void> _delete(SavedSite site) async {
    final ok = await confirmDeleteSite(context, site);
    if (!ok) return;
    await _store.remove(site.id);
    _snack('"${site.name}" deleted');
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
    if (_query.isNotEmpty) {
      _search.clear();
      setState(() => _query = '');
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
    if (q.isEmpty) return sites;
    return [
      for (final s in sites)
        if (s.name.toLowerCase().contains(q) || s.url.toLowerCase().contains(q))
          s,
    ];
  }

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
          title: LbWordmark(fontSize: _isTv ? 26 : 22, showSymbol: _isTv),
        ),
        floatingActionButton: _isTv
            ? null
            : DecoratedBox(
                decoration: const BoxDecoration(
                  borderRadius: BorderRadius.all(
                    Radius.circular(LbRadius.pill),
                  ),
                  boxShadow: LbShadow.fab,
                ),
                child: FloatingActionButton.extended(
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add link'),
                ),
              ),
        body: ListenableBuilder(
          listenable: _store,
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

  Widget _buildList(List<SavedSite> sites, double pad) {
    final shown = _filtered(sites);
    return ListView(
      padding: EdgeInsets.fromLTRB(pad, LbSpace.xxs, pad, 112),
      children: [
        _SearchField(
          controller: _search,
          hint:
              'Search ${sites.length} ${sites.length == 1 ? 'link' : 'links'}',
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: LbSpace.section),
        const LbSectionHeader(title: 'Your links'),
        const SizedBox(height: LbSpace.sm),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: LbSpace.lg),
            child: Text(
              'No links match "${_query.trim()}".',
              textAlign: TextAlign.center,
              style: LbType.body.copyWith(color: LbColors.textSecondary),
            ),
          )
        else
          LbGroup(
            children: [
              for (final site in shown)
                SiteRow(
                  key: ValueKey(site.id),
                  site: site,
                  onOpen: () => _openSite(site),
                  onEdit: () => _edit(site),
                  onDelete: () => _delete(site),
                ),
            ],
          ),
        const SizedBox(height: LbSpace.sm),
        const _StorageNote(),
      ],
    );
  }

  Widget _buildTvGrid(List<SavedSite> sites, double pad) {
    // TV gets an "Add a link" tile at the end (no floating button there).
    final count = sites.length + 1;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(pad, LbSpace.xs, pad, LbSpace.md),
          sliver: const SliverToBoxAdapter(
            child: LbSectionHeader(title: 'Your links'),
          ),
        ),
        SliverPadding(
          // Room around the tiles for the focus ring and scale.
          padding: EdgeInsets.fromLTRB(pad, LbSpace.xs, pad, LbSpace.tvPage),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisExtent: 120,
              mainAxisSpacing: LbSpace.md,
              crossAxisSpacing: LbSpace.md,
            ),
            delegate: SliverChildBuilderDelegate((context, i) {
              if (i >= sites.length) return AddSiteCard(onTap: _add);
              final site = sites[i];
              return SiteTvTile(
                key: ValueKey(site.id),
                site: site,
                autofocus: i == 0,
                onOpen: () => _openSite(site),
                onEdit: () => _edit(site),
                onDelete: () => _delete(site),
              );
            }, childCount: count),
          ),
        ),
      ],
    );
  }

  Widget _buildEmpty() {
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
            FilledButton.icon(
              autofocus: true,
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add link'),
            ),
          ],
        ),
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
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LbSize.search,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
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
          Expanded(child: Text('Saved on this device.', style: LbType.caption)),
        ],
      ),
    );
  }
}
