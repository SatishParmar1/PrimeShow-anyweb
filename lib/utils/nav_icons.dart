import 'package:flutter/material.dart';

import '../models/site_nav.dart';

/// Picks an icon for a website's page from its label and address.
///
/// Websites don't say which icon a menu item uses, so common words are
/// matched; anything else gets a plain page icon.
class NavIcons {
  NavIcons._();

  static const List<(List<String>, IconData, IconData)> _rules = [
    (['home', 'start'], Icons.home_outlined, Icons.home_rounded),
    (['search', 'find'], Icons.search_rounded, Icons.manage_search_rounded),
    (['movie', 'film', 'cinema'], Icons.movie_outlined, Icons.movie_rounded),
    (
      ['tv', 'show', 'series', 'episode'],
      Icons.live_tv_outlined,
      Icons.live_tv_rounded,
    ),
    (
      ['live', 'stream', 'channel'],
      Icons.connected_tv_outlined,
      Icons.connected_tv_rounded,
    ),
    (
      ['video', 'watch', 'clip', 'short', 'reel'],
      Icons.play_circle_outline_rounded,
      Icons.play_circle_rounded,
    ),
    (
      ['music', 'song', 'audio', 'podcast', 'radio'],
      Icons.music_note_outlined,
      Icons.music_note_rounded,
    ),
    (
      ['news', 'article', 'blog', 'stories', 'story', 'latest'],
      Icons.article_outlined,
      Icons.article_rounded,
    ),
    (
      ['sport', 'cricket', 'football', 'score', 'match'],
      Icons.sports_soccer_outlined,
      Icons.sports_soccer_rounded,
    ),
    (
      ['trend', 'popular', 'hot', 'top'],
      Icons.local_fire_department_outlined,
      Icons.local_fire_department_rounded,
    ),
    (
      ['explore', 'discover', 'browse', 'categor', 'genre'],
      Icons.explore_outlined,
      Icons.explore_rounded,
    ),
    (
      ['shop', 'store', 'product', 'deal', 'offer'],
      Icons.storefront_outlined,
      Icons.storefront_rounded,
    ),
    (
      ['cart', 'bag', 'basket'],
      Icons.shopping_bag_outlined,
      Icons.shopping_bag_rounded,
    ),
    (
      ['order', 'booking'],
      Icons.receipt_long_outlined,
      Icons.receipt_long_rounded,
    ),
    (
      ['account', 'profile', 'login', 'log in', 'sign in', 'signin'],
      Icons.person_outline_rounded,
      Icons.person_rounded,
    ),
    (
      ['message', 'chat', 'inbox', 'mail'],
      Icons.chat_bubble_outline_rounded,
      Icons.chat_bubble_rounded,
    ),
    (
      ['notification', 'alert', 'update'],
      Icons.notifications_none_rounded,
      Icons.notifications_rounded,
    ),
    (
      ['saved', 'favourite', 'favorite', 'wishlist', 'library', 'my list'],
      Icons.bookmark_border_rounded,
      Icons.bookmark_rounded,
    ),
    (
      ['setting', 'preference'],
      Icons.settings_outlined,
      Icons.settings_rounded,
    ),
    (
      ['help', 'faq', 'support', 'contact', 'about'],
      Icons.help_outline_rounded,
      Icons.help_rounded,
    ),
    (
      ['photo', 'image', 'gallery', 'picture'],
      Icons.photo_library_outlined,
      Icons.photo_library_rounded,
    ),
    (
      ['game', 'play'],
      Icons.sports_esports_outlined,
      Icons.sports_esports_rounded,
    ),
    (
      ['course', 'learn', 'class', 'lesson', 'study'],
      Icons.school_outlined,
      Icons.school_rounded,
    ),
    (
      ['event', 'calendar', 'schedule'],
      Icons.event_outlined,
      Icons.event_rounded,
    ),
    (['weather'], Icons.wb_sunny_outlined, Icons.wb_sunny_rounded),
    (
      ['map', 'location', 'near', 'place'],
      Icons.place_outlined,
      Icons.place_rounded,
    ),
  ];

  static (IconData, IconData) forLink(NavLink link) {
    final label = link.label.toLowerCase();
    final path = link.bare.toLowerCase();
    if (path == '/' || path.isEmpty) {
      return (Icons.home_outlined, Icons.home_rounded);
    }
    // The label first: it's what the user reads.
    for (final text in [label, path]) {
      for (final (words, icon, active) in _rules) {
        for (final w in words) {
          if (_hasWord(text, w)) return (icon, active);
        }
      }
    }
    return (Icons.article_outlined, Icons.article_rounded);
  }

  /// [word] at the start of a word in [text] (so "tv" matches "Live TV" but
  /// not "activity").
  static bool _hasWord(String text, String word) {
    var i = text.indexOf(word);
    while (i >= 0) {
      if (i == 0 || !_isLetter(text.codeUnitAt(i - 1))) return true;
      i = text.indexOf(word, i + 1);
    }
    return false;
  }

  static bool _isLetter(int c) =>
      (c >= 0x61 && c <= 0x7a) || (c >= 0x30 && c <= 0x39);
}
