import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../design/design.dart';
import '../services/tv_link_pairing.dart';

class TvLinkSender extends StatefulWidget {
  const TvLinkSender({super.key, required this.page});

  final String page;

  @override
  State<TvLinkSender> createState() => _TvLinkSenderState();
}

class _TvLinkSenderState extends State<TvLinkSender> {
  final _controller = MobileScannerController(formats: [BarcodeFormat.qrCode]);
  bool _sending = false;
  String? _status;
  String? _lastCode;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_sending || !mounted) return;
    for (final barcode in capture.barcodes) {
      final code = barcode.rawValue;
      if (code == null ||
          code == _lastCode ||
          TvLinkPairing.parsePairingCode(code) == null) {
        continue;
      }
      setState(() {
        _sending = true;
        _lastCode = code;
        _status = 'Sending page…';
      });
      try {
        await TvLinkPairing.send(code, widget.page);
        if (mounted) Navigator.of(context).pop(true);
      } catch (_) {
        if (!mounted) return;
        setState(
          () => _status =
              'Could not reach the TV. Check Wi-Fi and start a new code.',
        );
      } finally {
        if (mounted) setState(() => _sending = false);
      }
      break;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LbSettingsPage(
    title: 'Send to TV',
    backLabel: 'Site',
    subtitle:
        'On your TV, open Settings and choose Receive a link from your phone.',
    children: [
      const SizedBox(height: LbSpace.lg),
      AspectRatio(
        aspectRatio: 4 / 3,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(LbRadius.lg),
          child: MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => const Center(
              child: Padding(
                padding: EdgeInsets.all(LbSpace.md),
                child: Text(
                  'Camera unavailable. Allow camera access to scan the TV code.',
                ),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: LbSpace.sm),
      Semantics(
        liveRegion: true,
        child: Text(
          _status ??
              'Scan the TV code while both devices are on the same Wi-Fi.',
          style: LbType.body,
        ),
      ),
    ],
  );
}
