import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../models/site_settings.dart';
import '../services/app_telemetry.dart';
import '../services/privacy_store.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';

/// Arrow Up/Down move between fields and buttons (TV remotes), instead of
/// moving the text cursor.
const Map<ShortcutActivator, Intent> _dpadShortcuts = {
  SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
};

/// Add a new website, or update [existing]. Returns true when saved.
/// [initialUrl] fills the address of a new link (e.g. one opened from a
/// notification).
///
/// A blush sheet from the bottom on phones and tablets, a centred dialog on
/// TV.
Future<bool> showSiteEditor(
  BuildContext context, {
  required SiteStore store,
  SavedSite? existing,
  String? initialUrl,
}) async {
  final editor = _SiteEditor(
    store: store,
    existing: existing,
    initialUrl: initialUrl,
  );
  final bool? saved;
  if (AppDevice.isTv) {
    saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(LbSpace.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LbSpace.lg,
              LbSpace.xs,
              LbSpace.lg,
              LbSpace.lg,
            ),
            child: editor,
          ),
        ),
      ),
    );
  } else {
    saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      sheetAnimationStyle: linkBankSheetMotion(context),
      builder: (context) => AnimatedPadding(
        duration: existing != null || MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.fromLTRB(
          LbSpace.page,
          0,
          LbSpace.page,
          (existing == null ? LbSpace.sm : LbSpace.xl) +
              MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: existing == null
            ? SafeArea(
                top: false,
                minimum: const EdgeInsets.only(bottom: 8),
                child: editor,
              )
            : editor,
      ),
    );
  }
  return saved ?? false;
}

/// Asks before deleting. Returns true when the user confirmed.
Future<bool> confirmDeleteSite(BuildContext context, SavedSite site) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete link?'),
      content: Text('"${site.name}" will be removed from your links.'),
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
  return ok ?? false;
}

class _SiteEditor extends StatefulWidget {
  const _SiteEditor({required this.store, this.existing, this.initialUrl});

  final SiteStore store;
  final SavedSite? existing;
  final String? initialUrl;

  @override
  State<_SiteEditor> createState() => _SiteEditorState();
}

class _SiteEditorState extends State<_SiteEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _url = TextEditingController(
    text: widget.existing?.url ?? widget.initialUrl ?? '',
  );
  late final TextEditingController _startPage = TextEditingController(
    text: widget.existing?.startPage ?? '',
  );
  final _formKey = GlobalKey<FormState>();
  String? _urlError;
  bool _saving = false;
  late String? _folder = widget.existing?.folder;
  bool _adsTouched = false;
  late SiteSettings _settings = widget.existing == null
      ? const SiteSettings()
      : PrivacyStore.instance.settingsFor(widget.existing!);

  /// What the address field holds, as a link (for the preview card).
  SavedSite? _preview;

  bool get _isEdit => widget.existing != null;
  bool get _compactAdd => !_isEdit && !AppDevice.isTv;

  @override
  void initState() {
    super.initState();
    _url.addListener(_updatePreview);
    _name.addListener(_updatePreview);
    _updatePreview();
  }

  void _updatePreview() {
    final normalized = SiteStore.normalizeUrl(_url.text);
    final next = normalized == null
        ? null
        : SavedSite(
            id: widget.existing?.id ?? 'preview',
            name: _name.text.trim().isEmpty
                ? SiteStore.defaultNameFor(normalized)
                : _name.text.trim(),
            url: normalized,
          );
    if (next != _preview) setState(() => _preview = next);
  }

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    _startPage.dispose();
    super.dispose();
  }

  Future<void> _pickFolder() async {
    final picked = await showFolderPicker(
      context,
      folders: widget.store.folders,
      current: _folder,
    );
    if (picked == null || !mounted) return;
    setState(() => _folder = picked.isEmpty ? null : picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _urlError = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    final result = _isEdit
        ? await widget.store.update(
            widget.existing!.id,
            name: _name.text,
            url: _url.text,
            folder: _folder,
            startPage: _startPage.text,
          )
        : await widget.store.add(
            name: _name.text,
            url: _url.text,
            folder: _folder,
          );
    if (!mounted) return;
    setState(() => _saving = false);

    switch (result) {
      case SiteSaveResult.saved:
        if (!_isEdit) AppTelemetry.instance.log(UsageEvent.linkSaved);
        final id = _isEdit ? widget.existing!.id : widget.store.lastAdded?.id;
        if (id != null) {
          final site = widget.store.byId(id);
          // A new Primeshows link keeps its ads unless the user changed it.
          var s = _settings;
          if (!_isEdit && site != null && site.isPrimeshows && !_adsTouched) {
            s = s.copyWith(blockAds: false);
          }
          await PrivacyStore.instance.saveSettings(id, s);
        }
        if (!mounted) return;
        Navigator.pop(context, true);
      case SiteSaveResult.invalidUrl:
        setState(
          () => _urlError = 'Enter a valid web address, e.g. example.com',
        );
      case SiteSaveResult.duplicate:
        setState(() => _urlError = 'This link is already saved');
      case SiteSaveResult.notFound:
        Navigator.pop(context, false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: _dpadShortcuts,
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(child: _buildFields()),
            if (_compactAdd) ...[
              const SizedBox(height: LbSpace.sm),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: LbColors.plum,
                  minimumSize: const Size(0, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(LbRadius.lg),
                  ),
                ),
                onPressed: _saving ? null : _save,
                child: Text(_saving ? 'Saving…' : 'Save link'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFields() => SingleChildScrollView(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_compactAdd)
          Semantics(
            header: true,
            child: Text('Add link', style: LbType.section),
          )
        else
          LbSheetHeader(
            title: _isEdit ? 'Update link' : 'Add link',
            onCancel: _saving ? null : () => Navigator.pop(context, false),
            actionLabel: _isEdit ? 'Update' : 'Save',
            onAction: _saving ? null : _save,
            busy: _saving,
          ),
        const SizedBox(height: LbSpace.xs),
        _FieldLabel(_compactAdd ? 'Website address' : 'Web address'),
        const SizedBox(height: LbSpace.xs),
        Semantics(
          label: _compactAdd ? 'Website address' : 'Web address',
          child: TextFormField(
            controller: _url,
            autofocus: !_compactAdd,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: _compactAdd
                ? TextInputAction.done
                : TextInputAction.next,
            style: LbType.input,
            decoration: InputDecoration(
              hintText: 'example.com',
              errorText: _urlError,
              prefixIcon: Icon(
                _compactAdd ? Icons.link_rounded : Icons.language_rounded,
                size: 20,
              ),
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) {
                return 'Enter a web address';
              }
              if (SiteStore.normalizeUrl(v) == null) {
                return 'Enter a valid web address, e.g. example.com';
              }
              return null;
            },
            onChanged: (_) {
              if (_urlError != null) setState(() => _urlError = null);
            },
            onFieldSubmitted: _compactAdd ? (_) => _save() : null,
          ),
        ),
        if (_preview != null) ...[
          const SizedBox(height: LbSpace.sm),
          if (_compactAdd) const _FieldLabel('Preview'),
          _PreviewCard(site: _preview!, compact: _compactAdd),
        ],
        if (!_compactAdd) ..._nameFields(),
        if (_compactAdd) ...[
          const SizedBox(height: LbSpace.sm),
          const _FieldLabel('Folder'),
          const SizedBox(height: LbSpace.xs),
          OutlinedButton(
            onPressed: _pickFolder,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: LbSpace.sm),
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(LbRadius.lg),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.folder_outlined, size: 20),
                const SizedBox(width: LbSpace.xs),
                Expanded(child: Text(_folder ?? 'None', style: LbType.body)),
                const Icon(Icons.keyboard_arrow_down_rounded, size: 20),
              ],
            ),
          ),
          const SizedBox(height: LbSpace.sm),
          ExpansionTile(
            dense: true,
            maintainState: true,
            expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
            tilePadding: EdgeInsets.zero,
            shape: const Border(),
            collapsedShape: const Border(),
            leading: const Icon(Icons.tune_rounded, size: 20),
            title: Text('Advanced settings', style: LbType.bodyMedium),
            children: [..._nameFields(), ..._privacyFields()],
          ),
        ] else ...[
          _legacyFolder(),
          if (_isEdit) ..._startPageFields(),
          ..._privacyFields(),
        ],
      ],
    ),
  );

  List<Widget> _nameFields() => [
    const SizedBox(height: LbSpace.lg),
    const _FieldLabel('Name (optional)'),
    const SizedBox(height: LbSpace.xs),
    Semantics(
      label: 'Name (optional)',
      child: TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        maxLength: 40,
        style: LbType.input,
        decoration: const InputDecoration(
          hintText: 'Taken from the address if empty',
          counterText: '',
          prefixIcon: Icon(Icons.label_outline_rounded, size: 20),
        ),
        onFieldSubmitted: (_) => _save(),
      ),
    ),
    const SizedBox(height: LbSpace.sm),
  ];

  Widget _legacyFolder() => LbGroup(
    children: [
      LbRow(
        icon: Icons.folder_outlined,
        title: 'Folder',
        value: _folder ?? 'None',
        onTap: _pickFolder,
      ),
    ],
  );

  List<Widget> _startPageFields() => [
    const SizedBox(height: LbSpace.lg),
    const _FieldLabel('Start page (optional)'),
    const SizedBox(height: LbSpace.xs),
    TextFormField(
      controller: _startPage,
      keyboardType: TextInputType.url,
      autocorrect: false,
      enableSuggestions: false,
      style: LbType.input,
      decoration: const InputDecoration(
        hintText: 'https://example.com/dashboard',
        prefixIcon: Icon(Icons.home_outlined, size: 20),
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) return null;
        if (_preview?.validStartPage(value) == null) {
          return 'Enter a full address on this website';
        }
        return null;
      },
    ),
  ];

  List<Widget> _privacyFields() => [
    const LbGroupLabel('Sign-in'),
    SizedBox(
      width: double.infinity,
      child: SegmentedButton<bool>(
        showSelectedIcon: false,
        // Room around the words, which wrap centred when the text
        // is large or the screen narrow.
        style: SegmentedButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: LbSpace.sm,
            vertical: LbSpace.xs,
          ),
        ),
        segments: const [
          ButtonSegment(
            value: true,
            label: Text('Stay signed in', textAlign: TextAlign.center),
          ),
          ButtonSegment(
            value: false,
            label: Text('Private session', textAlign: TextAlign.center),
          ),
        ],
        selected: {_settings.keepSignedIn},
        onSelectionChanged: (s) => setState(
          () => _settings = _settings.copyWith(keepSignedIn: s.first),
        ),
      ),
    ),
    const SizedBox(height: LbSpace.xs),
    Text(
      _settings.keepSignedIn
          ? 'Cookies stay on this device and are never synced.'
          : "This site's cookies and data are deleted when you "
                'leave it.',
      style: LbType.caption,
    ),
    const LbGroupLabel('Protection'),
    LbGroup(
      children: [
        LbSwitchRow(
          icon: Icons.shield_outlined,
          title: 'Block ads and trackers',
          value: _settings.blockAds,
          onChanged: (v) => setState(() {
            _adsTouched = true;
            _settings = _settings.copyWith(blockAds: v);
          }),
        ),
        LbSwitchRow(
          icon: Icons.alt_route_rounded,
          title: 'Block redirects to other sites',
          value: _settings.blockRedirects,
          onChanged: (v) =>
              setState(() => _settings = _settings.copyWith(blockRedirects: v)),
        ),
      ],
    ),
  ];
}

/// The link as it will look: tile, name, address and whether the
/// connection is secure.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.site, this.compact = false});

  final SavedSite site;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final secure = site.isSecure;
    return Container(
      padding: const EdgeInsets.all(LbSpace.sm),
      decoration: BoxDecoration(
        color: compact ? Colors.transparent : LbColors.card,
        borderRadius: BorderRadius.circular(LbRadius.xl),
      ),
      child: Row(
        children: [
          LbSiteTile(
            name: site.name,
            domain: site.domain,
            isPrimeshows: site.isPrimeshows,
            size: LbSize.tileMedium,
          ),
          const SizedBox(width: LbSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  site.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LbType.bodyStrong,
                ),
                Text(
                  site.domain,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LbType.caption,
                ),
              ],
            ),
          ),
          if (!compact)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: LbSpace.xs,
                vertical: 3,
              ),
              decoration: BoxDecoration(
                color: secure ? LbColors.allowedBg : LbColors.dangerBg,
                borderRadius: BorderRadius.circular(LbRadius.sm),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    secure ? Icons.lock_rounded : Icons.lock_open_rounded,
                    size: 12,
                    color: secure ? LbColors.allowed : LbColors.danger,
                  ),
                  const SizedBox(width: LbSpace.xxs),
                  Text(
                    secure ? 'Secure' : 'Not secure',
                    style: LbType.tiny.copyWith(
                      color: secure ? LbColors.allowed : LbColors.danger,
                      fontWeight: FontWeight.w600,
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

/// Choose a folder, or make a new one. Returns the name, '' for no
/// folder, or null when cancelled.
Future<String?> showFolderPicker(
  BuildContext context, {
  required List<String> folders,
  String? current,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _FolderPicker(folders: folders, current: current),
  );
}

class _FolderPicker extends StatefulWidget {
  const _FolderPicker({required this.folders, this.current});

  final List<String> folders;
  final String? current;

  @override
  State<_FolderPicker> createState() => _FolderPickerState();
}

class _FolderPickerState extends State<_FolderPicker> {
  final TextEditingController _new = TextEditingController();

  @override
  void dispose() {
    _new.dispose();
    super.dispose();
  }

  void _addNew() {
    final name = SiteStore.cleanFolder(_new.text);
    if (name != null) Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    Widget choice(String label, String value) {
      final selected = (widget.current ?? '') == value;
      return LbRow(
        title: label,
        trailing: LbRowTrailing.none,
        autofocus: selected,
        leading: Icon(
          selected ? Icons.check_circle_rounded : Icons.circle_outlined,
          size: 20,
          color: selected ? LbColors.mauve : LbColors.chevron,
        ),
        onTap: () => Navigator.pop(context, value),
      );
    }

    return AlertDialog(
      title: const Text('Folder'),
      contentPadding: const EdgeInsets.fromLTRB(
        LbSpace.lg,
        LbSpace.md,
        LbSpace.lg,
        0,
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LbGroup(
                children: [
                  choice('None', ''),
                  for (final f in widget.folders) choice(f, f),
                ],
              ),
              const SizedBox(height: LbSpace.md),
              Semantics(
                label: 'New folder',
                child: TextField(
                  controller: _new,
                  textCapitalization: TextCapitalization.words,
                  maxLength: 24,
                  style: LbType.input,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addNew(),
                  decoration: InputDecoration(
                    hintText: 'New folder',
                    counterText: '',
                    prefixIcon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 20,
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Add folder',
                      onPressed: _addNew,
                      icon: const Icon(Icons.check_rounded),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

/// Small label above a field ("Web address").
class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    // Visual only: the field below carries the same words as its label.
    // Inset like LbGroupLabel, so every label on the sheet lines up.
    return ExcludeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxs),
        child: Text(text, style: LbType.label),
      ),
    );
  }
}
