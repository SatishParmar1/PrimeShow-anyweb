import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../design/design.dart';
import '../models/site_settings.dart';
import '../utils/app_device.dart';

/// "Find in page": a field, "2 of 5", previous / next and close, on a
/// white bar over the top of the site.
class FindBar extends StatefulWidget {
  const FindBar({
    super.key,
    required this.onSearch,
    required this.onNext,
    required this.onClose,
    this.current = 0,
    this.total = 0,
  });

  final ValueChanged<String> onSearch;
  final ValueChanged<bool> onNext;
  final VoidCallback onClose;

  /// 1-based match shown, and the number of matches.
  final int current;
  final int total;

  @override
  State<FindBar> createState() => _FindBarState();
}

class _FindBarState extends State<FindBar> {
  final TextEditingController _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    final has = _text.text.isNotEmpty;
    return Material(
      color: LbColors.card,
      elevation: 0,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: LbColors.hairline)),
        ),
        padding: EdgeInsets.symmetric(
          horizontal: tv ? LbSpace.lg : LbSpace.xs,
          vertical: LbSpace.xxs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Semantics(
                label: 'Find in page',
                child: TextField(
                  controller: _text,
                  autofocus: true,
                  style: LbType.input,
                  textInputAction: TextInputAction.search,
                  onChanged: (v) {
                    setState(() {});
                    widget.onSearch(v);
                  },
                  onSubmitted: (_) => widget.onNext(true),
                  decoration: InputDecoration(
                    hintText: 'Find in page',
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    suffixText: has
                        ? (widget.total == 0
                              ? 'No matches'
                              : '${widget.current} of ${widget.total}')
                        : null,
                    suffixStyle: LbType.caption,
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Previous match',
              onPressed: widget.total > 0 ? () => widget.onNext(false) : null,
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            IconButton(
              tooltip: 'Next match',
              onPressed: widget.total > 0 ? () => widget.onNext(true) : null,
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
            IconButton(
              tooltip: 'Close find',
              onPressed: widget.onClose,
              icon: const Icon(Icons.close_rounded),
            ),
          ],
        ),
      ),
    );
  }
}

/// Text size: smaller, the size in percent, larger, and Reset. Changes
/// apply to the page as you press. Returns when closed.
Future<void> showTextSizeSheet(
  BuildContext context, {
  required int initial,
  required ValueChanged<int> onChanged,
}) {
  final body = _TextSize(initial: initial, onChanged: onChanged);
  if (AppDevice.isTv) {
    return showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Padding(
            padding: const EdgeInsets.all(LbSpace.xl),
            child: body,
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    // Scrolls on a short screen (a phone on its side) instead of clipping.
    isScrollControlled: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.9,
    ),
    builder: (_) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        LbSpace.page,
        0,
        LbSpace.page,
        LbSpace.xl,
      ),
      child: body,
    ),
  );
}

class _TextSize extends StatefulWidget {
  const _TextSize({required this.initial, required this.onChanged});

  final int initial;
  final ValueChanged<int> onChanged;

  @override
  State<_TextSize> createState() => _TextSizeState();
}

class _TextSizeState extends State<_TextSize> {
  late int _zoom = widget.initial;

  void _set(int v) {
    final next = v.clamp(SiteSettings.minZoom, SiteSettings.maxZoom);
    if (next == _zoom) return;
    setState(() => _zoom = next);
    widget.onChanged(next);
    // ignore: deprecated_member_use
    SemanticsService.announce('Text $next percent', Directionality.of(context));
  }

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    const step = SiteSettings.zoomStep;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Text size',
          style: LbType.sheetTitle,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: LbSpace.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.filledTonal(
              tooltip: 'Smaller text',
              iconSize: tv ? 32 : 24,
              autofocus: true,
              onPressed: _zoom > SiteSettings.minZoom
                  ? () => _set(_zoom - step)
                  : null,
              icon: const Icon(Icons.text_decrease_rounded),
            ),
            SizedBox(
              width: tv ? 160 : 120,
              child: Text(
                '$_zoom%',
                textAlign: TextAlign.center,
                style: LbType.title.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Larger text',
              iconSize: tv ? 32 : 24,
              onPressed: _zoom < SiteSettings.maxZoom
                  ? () => _set(_zoom + step)
                  : null,
              icon: const Icon(Icons.text_increase_rounded),
            ),
          ],
        ),
        const SizedBox(height: LbSpace.md),
        Text(
          'Saved for this site.',
          textAlign: TextAlign.center,
          style: LbType.caption,
        ),
        const SizedBox(height: LbSpace.xs),
        TextButton(
          onPressed: _zoom == 100 ? null : () => _set(100),
          child: const Text('Reset to 100%'),
        ),
      ],
    );
  }
}

/// "Daybook tried to open promo.example.net" with Allow once and Always
/// allow, over the top of the site.
class RedirectBanner extends StatelessWidget {
  const RedirectBanner({
    super.key,
    required this.siteName,
    required this.host,
    required this.onAllowOnce,
    required this.onAlwaysAllow,
    required this.onDismiss,
  });

  final String siteName;
  final String host;
  final VoidCallback onAllowOnce;
  final VoidCallback onAlwaysAllow;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final tv = AppDevice.isTv;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Material(
        color: LbColors.midnight,
        borderRadius: BorderRadius.circular(LbRadius.xl),
        elevation: 6,
        shadowColor: LbColors.midnight.withValues(alpha: 0.4),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            LbSpace.md,
            LbSpace.sm,
            LbSpace.xxs,
            LbSpace.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Icon(
                      Icons.gpp_maybe_outlined,
                      color: LbColors.rose,
                      size: tv ? 28 : 22,
                    ),
                  ),
                  const SizedBox(width: LbSpace.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Redirect blocked',
                          style: (tv ? LbType.body : LbType.bodyStrong)
                              .copyWith(
                                color: LbColors.cream,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                        Text(
                          '$siteName tried to open $host',
                          style: (tv ? LbType.body : LbType.caption).copyWith(
                            color: LbColors.onDarkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Keep it blocked',
                    onPressed: onDismiss,
                    icon: const Icon(
                      Icons.close_rounded,
                      color: LbColors.onDarkSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: LbSpace.xs),
              Padding(
                padding: const EdgeInsets.only(right: LbSpace.sm),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: LbColors.cream,
                          side: const BorderSide(color: LbColors.onDarkFaint),
                        ),
                        onPressed: onAllowOnce,
                        child: const Text('Allow once'),
                      ),
                    ),
                    const SizedBox(width: LbSpace.xs),
                    Expanded(
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: LbColors.cream,
                          foregroundColor: LbColors.midnight,
                        ),
                        onPressed: onAlwaysAllow,
                        child: const Text('Always allow'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
