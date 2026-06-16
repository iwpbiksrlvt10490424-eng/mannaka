// 守護テスト: 結果カードの画像は imageUrls(_collectImageUrls) を使う。
// 背景(2026-06): Hotpepper写真は imageUrls(複数)に入り imageUrl(単数)はnull。
// _CompactCard が r.imageUrl(単数=null) を見ていたため「1位だけ写真・2位以降なし」
// になった。imageUrl単数の直接参照を禁止し、Hero/Compactで画像ソースを統一する。
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('結果カードは imageUrl(単数)を画像表示に直接使わない（_collectImageUrls/imageUrls経由）', () {
    final src = File('lib/screens/results_screen.dart').readAsStringSync();
    // CachedNetworkImage(imageUrl: r.imageUrl!) のような単数直接参照を禁止
    final bad = RegExp(r'imageUrl:\s*r\.imageUrl!').hasMatch(src);
    expect(bad, isFalse,
        reason: 'カード画像は r.imageUrl(単数・Hotpepperではnull) でなく '
            '_collectImageUrls(imageUrls優先) を使うこと。'
            '「1位だけ写真」バグの再発防止。');
  });

  test('カードの画像表示で imageUrls 由来のソース(_collectImageUrls)が使われている', () {
    final src = File('lib/screens/results_screen.dart').readAsStringSync();
    expect(src.contains('_collectImageUrls'), isTrue,
        reason: '_collectImageUrls(imageUrls優先のヘルパ)が使われていること');
  });
}
