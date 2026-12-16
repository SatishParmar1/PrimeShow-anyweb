import 'package:flutter/material.dart';

import '../design/design.dart';
import '../models/saved_site.dart';
import '../services/privacy_store.dart';

/// What the rule editor returns: the host and allowed / blocked, or
/// [remove] to delete the rule.
class RuleEdit {
  const RuleEdit(this.host, this.allowed, {this.remove = false});
  final String host;
  final bool allowed;
  final bool remove;
}

final RegExp _hostPattern = RegExp(
  r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$',
);

/// `https://Promo.Example.net/x` → `promo.example.net`; null if not a host.
String? cleanHost(String input) {
  var t = input.trim().toLowerCase();
  t = t.replaceFirst(RegExp(r'^[a-z][a-z0-9+.-]*://'), '');
  t = t.split(RegExp(r'[/?#:]')).first;
  if (t.startsWith('www.')) t = t.substring(4);
  return _hostPattern.hasMatch(t) ? t : null;
}

/// Add a rule, or change [host]'s rule (then it can also be removed).
Future<RuleEdit?> showRuleEditor(
  BuildContext context, {
  String? host,
  bool allowed = false,
}) {
  return showDialog<RuleEdit>(
    context: context,
    builder: (_) => _RuleEditor(host: host, allowed: allowed),
  );
}

class _RuleEditor extends StatefulWidget {
  const _RuleEditor({this.host, required this.allowed});

  final String? host;
  final bool allowed;

  @override
  State<_RuleEditor> createState() => _RuleEditorState();
}

class _RuleEditorState extends State<_RuleEditor> {
  late final TextEditingController _host = TextEditingController(
    text: widget.host ?? '',
  );
  late bool _allowed = widget.allowed;
  String? _error;

  bool get _isNew => widget.host == null;

  @override
  void dispose() {
    _host.dispose();
    super.dispose();
  }

  void _save() {
    final host = cleanHost(_host.text);
    if (host == null) {
      setState(
        () => _error = 'Enter a site address, e.g. accounts.example.com',
      );
      return;
    }
    Navigator.pop(context, RuleEdit(host, _allowed));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(_isNew ? 'Add a rule' : widget.host!),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isNew) ...[
              Semantics(
                label: 'Site address',
                child: TextField(
                  controller: _host,
                  autofocus: true,
                  keyboardType: TextInputType.url,
                  autocorrect: false,
                  style: LbType.input,
                  onChanged: (_) {
                    if (_error != null) setState(() => _error = null);
                  },
                  decoration: InputDecoration(
                    hintText: 'accounts.example.com',
                    errorText: _error,
                    errorMaxLines: 2,
                    prefixIcon: const Icon(Icons.language_rounded, size: 20),
                  ),
                ),
              ),
              const SizedBox(height: LbSpace.md),
            ],
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, label: Text('Allow')),
                ButtonSegment(value: false, label: Text('Block')),
              ],
              selected: {_allowed},
              onSelectionChanged: (s) => setState(() => _allowed = s.first),
            ),
            const SizedBox(height: LbSpace.xs),
            Text(
              _allowed
                  ? 'Pages on this site open inside the link, for example '
                        'to sign in.'
                  : 'This site can never open from the link.',
              style: LbType.caption,
            ),
          ],
        ),
      ),
      actions: [
        if (!_isNew)
          TextButton(
            style: TextButton.styleFrom(foregroundColor: LbColors.danger),
            onPressed: () => Navigator.pop(
              context,
              RuleEdit(widget.host!, _allowed, remove: true),
            ),
            child: const Text('Remove'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// One rule: a green tick or a red block sign, the host, and its state.
class RuleRow extends StatelessWidget {
  const RuleRow({
    super.key,
    required this.host,
    required this.allowed,
    required this.onTap,
  });

  final String host;
  final bool allowed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = allowed ? LbColors.allowed : LbColors.danger;
    return LbRow(
      title: host,
      leading: Icon(
        allowed ? Icons.check_circle_outline_rounded : Icons.block_rounded,
        size: 20,
        color: color,
      ),
      value: allowed ? 'Allowed' : 'Blocked',
      valueColor: color,
      trailing: LbRowTrailing.none,
      onTap: onTap,
    );
  }
}

/// Opens the editor for [site]'s rule on [host] (or a new rule) and saves
/// the result.
Future<void> editRule(
  BuildContext context,
  SavedSite site, {
  String? host,
}) async {
  final store = PrivacyStore.instance;
  final settings = store.settingsFor(site);
  final edit = await showRuleEditor(
    context,
    host: host,
    allowed: host == null ? true : settings.rules[host] ?? false,
  );
  if (edit == null) return;
  var next = settings;
  if (host != null && host != edit.host) next = next.withRule(host, null);
  next = next.withRule(edit.host, edit.remove ? null : edit.allowed);
  await store.saveSettings(site.id, next);
}
