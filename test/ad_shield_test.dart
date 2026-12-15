import 'package:flutter_test/flutter_test.dart';
import 'package:prime/utils/ad_block.dart';
import 'package:prime/utils/ad_shield_js.dart';

void main() {
  test('the shield script carries the blocked ad servers', () {
    final js = AdShieldJs.source();
    expect(js, isNot(contains('__AD_DOMAINS__')));
    for (final d in AdBlock.domains) {
      expect(js, contains('"$d"'));
    }
    expect(js, contains('adsbygoogle'));
  });
}
