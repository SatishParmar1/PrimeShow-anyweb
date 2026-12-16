import 'dart:convert';
import 'dart:typed_data';

import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

import 'link_backup.dart';
import 'site_store.dart';

/// Reads Netscape bookmark HTML exports without rendering or executing the file.
abstract final class BrowserBookmarks {
  static List<BackupLink> decode(Uint8List bytes) {
    if (bytes.length > LinkBackup.maxBytes) {
      throw const FormatException('Bookmark files must be 2 MB or smaller.');
    }
    final document = html.parse(utf8.decode(bytes, allowMalformed: true));
    final root = document.querySelector('dl');
    if (root == null) {
      throw const FormatException('Choose a browser bookmark HTML export.');
    }
    final links = <BackupLink>[];
    final pending = <({Element node, String? folder, bool list})>[
      (node: root, folder: null, list: true),
    ];
    while (pending.isNotEmpty) {
      final entry = pending.removeLast();
      final element = entry.node;
      if (element.localName == 'a') {
        final raw = element.attributes['href'];
        final uri = raw == null ? null : Uri.tryParse(raw.trim());
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.authority.contains('@') ||
            raw!.length > 4096) {
          continue;
        }
        final url = SiteStore.normalizeUrl(uri.toString());
        if (url == null) continue;
        if (links.length >= LinkBackup.maxLinks) {
          throw const FormatException(
            'Import up to 1,000 bookmarks at a time.',
          );
        }
        final name = element.text.trim();
        links.add((
          name: String.fromCharCodes(name.runes.take(80)),
          url: url,
          folder: entry.folder,
          pinned: false,
          startPage: null,
        ));
        continue;
      }
      if (!entry.list && element.localName != 'dt') continue;
      final children = <({Element node, String? folder, bool list})>[];
      String? pendingFolder;
      for (final child in element.children) {
        final tag = child.localName;
        if (tag == 'h3') {
          pendingFolder = SiteStore.cleanFolder(child.text);
        } else if (tag == 'dl') {
          children.add((
            node: child,
            folder: pendingFolder ?? entry.folder,
            list: true,
          ));
          pendingFolder = null;
        } else if (tag == 'dt') {
          children.add((node: child, folder: entry.folder, list: false));
          pendingFolder = child.children.any((node) => node.localName == 'dl')
              ? null
              : SiteStore.cleanFolder(
                  child.children
                      .where((node) => node.localName == 'h3')
                      .firstOrNull
                      ?.text,
                );
        } else if (tag == 'a') {
          children.add((node: child, folder: entry.folder, list: false));
          pendingFolder = null;
        }
      }
      pending.addAll(children.reversed);
    }
    return links;
  }
}
