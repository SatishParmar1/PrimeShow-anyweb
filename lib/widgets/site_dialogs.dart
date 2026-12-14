import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';

/// Arrow Up/Down move between fields and buttons (TV remotes), instead of
/// moving the text cursor.
const Map<ShortcutActivator, Intent> _dpadShortcuts = {
  SingleActivator(LogicalKeyboardKey.arrowDown): NextFocusIntent(),
  SingleActivator(LogicalKeyboardKey.arrowUp): PreviousFocusIntent(),
};

/// Add a new website, or update [existing]. Returns true when saved.
///
/// A blush sheet from the bottom on phones and tablets, a centred dialog on
/// TV.
Future<bool> showSiteEditor(
  BuildContext context, {
  required SiteStore store,
  SavedSite? existing,
}) async {
  final editor = _SiteEditor(store: store, existing: existing);
  final bool? saved;
  if (AppDevice.isTv) {
    saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.all(LbSpace.xxl),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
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
      builder: (context) => Padding(
        padding: EdgeInsets.fromLTRB(
          LbSpace.page,
          0,
          LbSpace.page,
          LbSpace.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: editor,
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
  const _SiteEditor({required this.store, this.existing});

  final SiteStore store;
  final SavedSite? existing;

  @override
  State<_SiteEditor> createState() => _SiteEditorState();
}

class _SiteEditorState extends State<_SiteEditor> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.name ?? '',
  );
  late final TextEditingController _url = TextEditingController(
    text: widget.existing?.url ?? '',
  );
  final _formKey = GlobalKey<FormState>();
  String? _urlError;
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void dispose() {
    _name.dispose();
    _url.dispose();
    super.dispose();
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
          )
        : await widget.store.add(name: _name.text, url: _url.text);
    if (!mounted) return;
    setState(() => _saving = false);

    switch (result) {
      case SiteSaveResult.saved:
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
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LbSheetHeader(
                title: _isEdit ? 'Update link' : 'Add link',
                onCancel: _saving ? null : () => Navigator.pop(context, false),
                actionLabel: _isEdit ? 'Update' : 'Save',
                onAction: _saving ? null : _save,
                busy: _saving,
              ),
              const SizedBox(height: LbSpace.xs),
              const _FieldLabel('Web address'),
              const SizedBox(height: LbSpace.xs),
              Semantics(
                label: 'Web address',
                child: TextFormField(
                  controller: _url,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  enableSuggestions: false,
                  textInputAction: TextInputAction.next,
                  style: LbType.input,
                  decoration: InputDecoration(
                    hintText: 'example.com',
                    errorText: _urlError,
                    prefixIcon: const Icon(Icons.language_rounded, size: 20),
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
                ),
              ),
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
              const SizedBox(height: LbSpace.xs),
              Text('Saved on this device.', style: LbType.caption),
            ],
          ),
        ),
      ),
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
    return ExcludeSemantics(child: Text(text, style: LbType.label));
  }
}
