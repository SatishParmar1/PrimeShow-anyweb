import 'package:flutter/material.dart';

import '../design/design.dart';
import '../services/site_store.dart';
import '../utils/app_device.dart';
import '../widgets/site_card.dart';

class PinOrderScreen extends StatelessWidget {
  const PinOrderScreen({super.key, required this.store});

  final SiteStore store;

  Future<void> _move(BuildContext context, String id, int offset) async {
    try {
      await store.movePinned(id, offset);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not save the new pin order')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final sites = store.pinned;
      final tv = AppDevice.isTv;
      return LbSettingsPage(
        title: 'Reorder pinned links',
        backLabel: 'Links',
        subtitle: tv ? 'This order runs left to right on Home.' : null,
        children: [
          const SizedBox(height: LbSpace.md),
          LbGroup(
            children: [
              for (final (index, site) in sites.indexed)
                Padding(
                  key: ValueKey(site.id),
                  padding: const EdgeInsets.symmetric(horizontal: LbSpace.sm),
                  child: Row(
                    children: [
                      SiteAvatar(site: site, size: 32),
                      const SizedBox(width: LbSpace.sm),
                      Expanded(
                        child: Text(site.name, style: LbType.bodyMedium),
                      ),
                      IconButton(
                        autofocus: index == 1,
                        tooltip: tv
                            ? 'Move ${site.name} left'
                            : 'Move ${site.name} up',
                        onPressed: index == 0
                            ? null
                            : () => _move(context, site.id, -1),
                        icon: Icon(
                          tv
                              ? Icons.arrow_back_rounded
                              : Icons.arrow_upward_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: tv
                            ? 'Move ${site.name} right'
                            : 'Move ${site.name} down',
                        onPressed: index == sites.length - 1
                            ? null
                            : () => _move(context, site.id, 1),
                        icon: Icon(
                          tv
                              ? Icons.arrow_forward_rounded
                              : Icons.arrow_downward_rounded,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      );
    },
  );
}
