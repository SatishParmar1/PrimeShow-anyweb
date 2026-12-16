import 'saved_site.dart';

/// One opening of a folder. Only the selected site has a live WebView.
class SiteGroupSession {
  SiteGroupSession(Iterable<String> ids)
    : siteIds = List.unmodifiable(ids.toSet());

  final List<String> siteIds;
  final Map<String, String> _pages = {};

  void rememberPage(SavedSite site, String url, {required bool keepSignedIn}) {
    _pages.remove(site.id);
    if (keepSignedIn && siteIds.contains(site.id)) {
      final page = site.validStartPage(url);
      if (page != null) _pages[site.id] = page;
    }
  }

  String? pageFor(SavedSite site, {required bool keepSignedIn}) {
    if (!keepSignedIn) _pages.remove(site.id);
    return site.validStartPage(_pages[site.id]);
  }
}
