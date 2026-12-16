import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../services/tv_link_pairing.dart';

/// Requests a link from a phone camera and lets the TV user review it before
/// handing it to the standard website opener.
Future<void> showTvLinkReceiver(
  BuildContext context, {
  required void Function(String url) onOpen,
}) async {
  final url = await showDialog<String>(
    context: context,
    builder: (_) => const _TvLinkReceiver(),
  );
  if (url != null && context.mounted) onOpen(url);
}

class _TvLinkReceiver extends StatefulWidget {
  const _TvLinkReceiver();

  @override
  State<_TvLinkReceiver> createState() => _TvLinkReceiverState();
}

class _TvLinkReceiverState extends State<_TvLinkReceiver> {
  TvLinkPairing? _session;
  String? _received;
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    try {
      final session = await TvLinkPairing.start();
      if (!mounted) {
        await session.close();
        return;
      }
      setState(() => _session = session);
      final result = await session.result;
      if (!mounted) return;
      setState(() {
        _session = null;
        _received = result;
        if (result == null) {
          _problem = 'This code expired. Start a new pairing.';
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _problem = 'Connect the TV to the same local network as your phone.';
      });
    }
  }

  @override
  void dispose() {
    final session = _session;
    if (session != null) unawaited(session.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final url = _received;
    final session = _session;
    final problem = _problem;
    return AlertDialog(
      title: Text(url == null ? 'Send from phone' : 'Open this link?'),
      content: SizedBox(
        width: 360,
        child: url != null
            ? Text(url, maxLines: 4, overflow: TextOverflow.ellipsis)
            : problem != null
            ? Text(problem)
            : session == null
            ? const Text('Starting pairing…')
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Connect both devices to the same network. Scan the code '
                    'with your phone camera, then paste a website address.',
                  ),
                  const SizedBox(height: 16),
                  QrImageView(
                    data: session.address.toString(),
                    size: 196,
                    backgroundColor: Colors.white,
                    semanticsLabel: 'Phone pairing QR code',
                  ),
                  const SizedBox(height: 12),
                  const Text('One link per code. Expires in five minutes.'),
                ],
              ),
      ),
      actions: [
        TextButton(
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(),
          child: Text(url == null ? 'Close' : 'Cancel'),
        ),
        if (problem != null)
          FilledButton(
            onPressed: () {
              setState(() => _problem = null);
              unawaited(_start());
            },
            child: const Text('Try again'),
          ),
        if (url != null)
          FilledButton(
            onPressed: () => Navigator.of(context).pop(url),
            child: const Text('Open link'),
          ),
      ],
    );
  }
}
