import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/browser_bookmarks.dart';
import '../services/link_backup.dart';
import '../services/site_store.dart';

class LinkBackupScreen extends StatefulWidget {
  const LinkBackupScreen({super.key});

  @override
  State<LinkBackupScreen> createState() => _LinkBackupScreenState();
}

class _LinkBackupScreenState extends State<LinkBackupScreen> {
  final _store = SiteStore.instance;
  bool _busy = false;

  Future<void> _run(Future<String?> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await operation();
    } on FormatException catch (error) {
      message = error.message;
    } catch (_) {
      message = 'Could not finish the backup operation. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<String?> _export() async {
    final bytes = await compute(LinkBackup.encode, [
      ..._store.pinned,
      ..._store.sites.where((site) => !site.pinned),
    ]);
    if (!mounted) return null;
    final path = await FilePicker.platform.saveFile(
      fileName: 'linkbank-backup.json',
      type: FileType.custom,
      allowedExtensions: const ['json'],
      bytes: bytes,
      lockParentWindow: true,
    );
    return kIsWeb || path != null ? 'Links exported' : null;
  }

  Future<String?> _import({bool browserBookmarks = false}) async {
    final picked = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: browserBookmarks
          ? const ['html', 'htm']
          : const ['json'],
      withData: false,
      withReadStream: true,
      lockParentWindow: true,
    );
    if (!mounted || picked == null) return null;
    final file = picked.files.single;
    if (file.size > LinkBackup.maxBytes) {
      throw const FormatException('Import files must be 2 MB or smaller.');
    }
    final bytes = await LinkBackup.read(
      file.readStream ?? file.xFile.openRead(),
    );
    final links = await compute(
      browserBookmarks ? BrowserBookmarks.decode : LinkBackup.decode,
      bytes,
    );
    if (!mounted) return null;
    if (links.isEmpty) return 'No supported web links found';
    final count = links.length;
    final newCount = _store.countNewLinks(links);
    if (newCount == 0) {
      return 'All $count links are already saved or duplicated';
    }
    final duplicates = count - newCount;
    final folders = {for (final link in links) ?link.folder}.toList()..sort();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Import $newCount ${newCount == 1 ? 'link' : 'links'}?'),
        content: Text(
          [
            '$duplicates ${duplicates == 1 ? 'duplicate' : 'duplicates'} will be skipped.',
            if (folders.isNotEmpty)
              'Folders in the file: ${folders.take(8).join(', ')}${folders.length > 8 ? ' and ${folders.length - 8} more' : ''}',
          ].join('\n\n'),
        ),
        actions: [
          TextButton(
            autofocus: true,
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return null;
    final result = await _store.importLinks(links);
    final added = result.added;
    final skipped = result.skipped;
    if (skipped == 0) {
      return '$added ${added == 1 ? 'link' : 'links'} imported';
    }
    return '$added imported, $skipped already saved or duplicated';
  }

  @override
  Widget build(BuildContext context) => LbSettingsPage(
    title: 'Back up links',
    backLabel: 'Settings',
    children: [
      const SizedBox(height: LbSpace.md),
      Text(
        'Save your links, folders, pins and start pages to a file. '
        'Cookies and sign-in sessions stay on this device.',
        style: LbType.body.copyWith(color: LbColors.textSecondary),
      ),
      const SizedBox(height: LbSpace.md),
      LbGroup(
        children: [
          LbRow(
            icon: Icons.file_upload_outlined,
            title: 'Export links',
            onTap: _busy ? null : () => _run(_export),
          ),
          LbRow(
            icon: Icons.file_download_outlined,
            title: 'Import links',
            subtitle: 'Keep existing links and add new ones',
            autofocus: true,
            onTap: _busy ? null : () => _run(_import),
          ),
          LbRow(
            icon: Icons.bookmarks_outlined,
            title: 'Import browser bookmarks',
            subtitle: 'From a Chrome, Edge or Firefox HTML export',
            onTap: _busy
                ? null
                : () => _run(() => _import(browserBookmarks: true)),
          ),
        ],
      ),
      if (_busy) ...[
        const SizedBox(height: LbSpace.md),
        const LinearProgressIndicator(semanticsLabel: 'Processing backup'),
      ],
    ],
  );
}
