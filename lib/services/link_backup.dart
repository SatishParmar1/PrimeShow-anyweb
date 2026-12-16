import 'dart:convert';
import 'dart:typed_data';

import '../models/saved_site.dart';
import 'site_store.dart';

/// Versioned, portable bookmark data. Browser data stays on the device.
abstract final class LinkBackup {
  static const _format = 'linkbank-links';
  static const _version = 1;
  static const maxBytes = 2 * 1024 * 1024;
  static const maxLinks = 1000;

  static Uint8List encode(List<SavedSite> sites) {
    _checkLinkCount(sites.length);
    final bytes = const Utf8Encoder().convert(
      const JsonEncoder.withIndent('  ').convert({
        'format': _format,
        'version': _version,
        'links': [
          for (final site in sites)
            {
              'name': site.name,
              'url': site.uri.replace(userInfo: '').toString(),
              if (site.folder != null) 'folder': site.folder,
              'pinned': site.pinned,
              if (site.startPage != null) 'startPage': site.startPage,
            },
        ],
      }),
    );
    _checkSize(bytes.length);
    return bytes;
  }

  static Future<Uint8List> read(Stream<List<int>> stream) async {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      _checkSize(bytes.length + chunk.length);
      bytes.add(chunk);
    }
    return bytes.takeBytes();
  }

  static List<BackupLink> decode(Uint8List bytes) {
    _checkSize(bytes.length);
    final Object? document;
    try {
      document = jsonDecode(utf8.decode(bytes));
    } on FormatException {
      throw const FormatException('This file is not a valid LinkBank backup.');
    }
    if (document is! Map || document['format'] != _format) {
      throw const FormatException('This file is not a LinkBank backup.');
    }
    if (document['version'] is! int || document['version'] != _version) {
      throw const FormatException('This backup version is not supported.');
    }
    final links = document['links'];
    if (links is! List) {
      throw const FormatException('The backup is missing its list of links.');
    }
    _checkLinkCount(links.length);
    return links.map(_decodeLink).toList(growable: false);
  }

  static BackupLink _decodeLink(Object? value) {
    if (value case {
      'name': final String name,
      'url': final String url,
      'pinned': final bool pinned,
    }) {
      final folder = value['folder'];
      final startPage = value['startPage'];
      if ((folder == null || folder is String) &&
          (startPage == null || startPage is String)) {
        return (
          name: name,
          url: url,
          folder: folder as String?,
          pinned: pinned,
          startPage: startPage as String?,
        );
      }
    }
    throw const FormatException('The backup contains an invalid link.');
  }

  static void _checkSize(int size) {
    if (size > maxBytes) {
      throw const FormatException('Link backups must be 2 MB or smaller.');
    }
  }

  static void _checkLinkCount(int count) {
    if (count > maxLinks) {
      throw const FormatException('A backup can contain up to 1,000 links.');
    }
  }
}
