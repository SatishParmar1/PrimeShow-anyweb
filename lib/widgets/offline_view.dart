import 'package:flutter/material.dart';

import '../design/design.dart';

/// Shown when the page can't be loaded. The shell reloads automatically when
/// the connection comes back.
class OfflineView extends StatelessWidget {
  const OfflineView({
    super.key,
    required this.isOffline,
    required this.onRetry,
    required this.siteName,
    this.retrying = false,
  });

  /// true → "No internet", false → generic "couldn't load" message.
  final bool isOffline;
  final VoidCallback onRetry;
  final String siteName;
  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final title = isOffline ? 'You\'re offline' : 'Couldn\'t load the page';
    final message = isOffline
        ? 'Check your Wi-Fi or mobile data. We\'ll reload automatically as soon as you\'re back online.'
        : 'Something went wrong while loading $siteName. Please try again.';

    return ColoredBox(
      color: LbColors.page,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: LbSpace.xxl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LbStateIcon(
                  icon: isOffline
                      ? Icons.wifi_off_rounded
                      : Icons.cloud_off_rounded,
                ),
                const SizedBox(height: LbSpace.xl),
                Semantics(
                  liveRegion: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: LbType.stateTitle,
                  ),
                ),
                const SizedBox(height: LbSpace.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: LbType.body.copyWith(
                    color: LbColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: LbSpace.xxl),
                FilledButton.icon(
                  autofocus: true,
                  onPressed: retrying ? null : onRetry,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(180, LbSize.button + 4),
                  ),
                  icon: retrying
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: LbColors.cream,
                          ),
                        )
                      : const Icon(Icons.refresh_rounded),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
