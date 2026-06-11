// コスト圧縮②の回帰テスト: Google Places(有料)を呼ぶ条件の凍結。
// 仕様: Hotpepper(無料)が失敗した時、または件数が10件未満の時のみGoogleを呼ぶ。
import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/providers/search_provider.dart';

void main() {
  group('コスト圧縮②: Google呼び出しゲート', () {
    test('HPが10件以上 → Googleを呼ばない（コスト0）', () {
      expect(SearchNotifier.shouldFetchGoogle(hpFailed: false, hpCount: 10), false);
      expect(SearchNotifier.shouldFetchGoogle(hpFailed: false, hpCount: 100), false);
    });
    test('HPが薄い(9件以下) → Googleで補完', () {
      expect(SearchNotifier.shouldFetchGoogle(hpFailed: false, hpCount: 9), true);
      expect(SearchNotifier.shouldFetchGoogle(hpFailed: false, hpCount: 0), true);
    });
    test('HP失敗 → 件数に関わらずGoogleで縮退', () {
      expect(SearchNotifier.shouldFetchGoogle(hpFailed: true, hpCount: 100), true);
    });
  });
}
