import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:prime/services/tv_link_pairing.dart';

void main() {
  test('requires a web URL without embedded credentials', () {
    expect(
      TvLinkPairing.parseWebsite(' https://example.com/page?q=one '),
      Uri.parse('https://example.com/page?q=one'),
    );
    for (final invalid in [
      'example.com',
      'javascript:alert(1)',
      'file:///sdcard/notes',
      'https://name:secret@example.com',
      'https:///missing-host',
      'https://example.com/a b',
      'https://example.com/${'a' * 4096}',
    ]) {
      expect(TvLinkPairing.parseWebsite(invalid), isNull, reason: invalid);
    }
  });

  test(
    'rejects unauthorized submissions and receives one valid link',
    () async {
      final pairing = await TvLinkPairing.start(
        address: InternetAddress.loopbackIPv4,
      );
      addTearDown(pairing.close);
      final client = HttpClient();
      addTearDown(() => client.close(force: true));
      final origin = pairing.address.origin;
      final endpoint = Uri.parse('$origin/send');

      Future<int> send({required String token, required String from}) async {
        const url = 'https://example.com/notes';
        final request = await client.postUrl(endpoint);
        request.contentLength = url.length;
        request.headers
          ..set('origin', from)
          ..set('x-linkbank-pairing', token);
        request.write(url);
        final response = await request.close();
        await response.drain<void>();
        return response.statusCode;
      }

      final token = pairing.address.fragment;
      expect(await send(token: 'invalid', from: origin), HttpStatus.forbidden);
      expect(
        await send(token: token, from: 'https://other.test'),
        HttpStatus.forbidden,
      );
      expect(await send(token: token, from: origin), HttpStatus.noContent);
      expect(await pairing.result, 'https://example.com/notes');
    },
  );

  test('expiration closes the listener and releases the receiver', () async {
    final pairing = await TvLinkPairing.start(
      address: InternetAddress.loopbackIPv4,
      lifetime: const Duration(milliseconds: 10),
    );
    addTearDown(pairing.close);
    expect(await pairing.result, isNull);
  });
}
