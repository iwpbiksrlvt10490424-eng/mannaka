// E1 グロース用ヘルパーのテスト。
// buildInviteFriendsText は LINE 招待動線の中核なので、本文構造
// （見出し・署名・App Store URL の位置）を byte-frozen で守る。

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/utils/share_utils.dart';

void main() {
  group('buildInviteFriendsText [E1]', () {
    test('hostName なしで本文と URL のみが出る', () {
      final text = ShareUtils.buildInviteFriendsText();
      expect(text.contains('集合場所、これで決まるよ'), isTrue);
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue);
      // 署名は出ない
      expect(text.contains('— '), isFalse);
    });

    test('hostName ありで「— <name> より」の署名が入る', () {
      final text = ShareUtils.buildInviteFriendsText(hostName: 'りょうた');
      expect(text.contains('— りょうた より\n'), isTrue);
    });

    test('hostName が空白だけのときは署名なし（trim 検証）', () {
      final text = ShareUtils.buildInviteFriendsText(hostName: '   ');
      expect(text.contains('— '), isFalse);
    });

    test('末尾は App Store URL で改行なしで終わる', () {
      final text = ShareUtils.buildInviteFriendsText(hostName: 'りょうた');
      expect(text.endsWith('\n'), isFalse);
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue);
    });
  });
}
