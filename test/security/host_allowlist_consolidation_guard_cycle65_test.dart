// TDD Red フェーズ（Cycle 65 構造ガード: ホスト許可リスト判定の 1 ファイル集約）
//
// 受け入れ条件:
//   (1) 共通ヘルパー `isHttpsHostAllowed` の定義は
//       lib/utils/host_allowlist.dart の 1 箇所のみ。
//   (2) reservation_url.dart / trusted_photo_url.dart は自前の host サフィックス
//       判定を捨て、共通ヘルパーへの委譲に置換する
//       （公開シグネチャ `isReservationUrlAllowed` / `isTrustedAuthorPhotoUrl` は
//       不変 — cycle57/cycle64 構造ガードが引き続き機械検査する）。
//   (3) lib/ 全域で host サフィックス判定（`host.endsWith(`）が
//       host_allowlist.dart 以外に存在しない — 3 つ目のコピペ増殖を遮断する。
//
// 純粋なロジックの境界値は test/utils/host_allowlist_cycle65_test.dart で網羅する。
// 本テストは「将来の改修で判定ロジックが再びコピペ分散する」ことを防ぐ
// ソース構造ガード。
//
// 非接触厳守: firestore.rules / functions/（TS 版 reservationUrl.ts は別言語
// 並行実装のため対象外）/ restaurant_detail_screen.dart /
// place_reviews_service.dart は本 Cycle のスコープ外。

import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

// Cycle 66: lib/ 全域走査の除外述語。
// 唯一の正規ヘルパー lib/utils/host_allowlist.dart「だけ」を走査から除外する。
// endsWith だと lib/myutils/host_allowlist.dart 等の名前流用パスまで除外され、
// ガードが守るべき「ドット境界なし endsWith すり抜け」と同型の穴をガード自身が
// 持つことになる（Cycle 65 Critic WARNING-1）。完全一致比較で実装すること。
bool isCanonicalHostAllowlistFile(String path) =>
    path == 'lib/utils/host_allowlist.dart';

void main() {
  group('Cycle 65 ホスト許可リスト判定の共通ヘルパー集約', () {
    test('isHttpsHostAllowed が lib/utils/host_allowlist.dart に定義されている', () {
      final f = File('lib/utils/host_allowlist.dart');
      expect(f.existsSync(), isTrue,
          reason: '共通ヘルパーとして utils へ新設する（共通処理は 1 箇所のみ）。');
      expect(
        f.readAsStringSync().contains('bool isHttpsHostAllowed('),
        isTrue,
        reason: 'ヘルパー関数本体は host_allowlist.dart に置く。',
      );
    });

    test('reservation_url.dart が共通ヘルパーへ委譲している', () {
      final src = File('lib/utils/reservation_url.dart').readAsStringSync();
      expect(
        src.contains('host_allowlist.dart'),
        isTrue,
        reason: '共通ヘルパーを import すること（相対 / package 形式は問わない）。',
      );
      expect(
        src.contains('isHttpsHostAllowed'),
        isTrue,
        reason: 'isReservationUrlAllowed は自前判定を捨てて委譲すること。'
            'シグネチャと真理値表は不変（cycle57/60 既存テストは無修正 Green）。',
      );
    });

    test('trusted_photo_url.dart が共通ヘルパーへ委譲している', () {
      final src = File('lib/utils/trusted_photo_url.dart').readAsStringSync();
      expect(
        src.contains('host_allowlist.dart'),
        isTrue,
        reason: '共通ヘルパーを import すること（相対 / package 形式は問わない）。',
      );
      expect(
        src.contains('isHttpsHostAllowed'),
        isTrue,
        reason: 'isTrustedAuthorPhotoUrl は自前判定を捨てて委譲すること。'
            'シグネチャと真理値表は不変（cycle64 既存テストは無修正 Green）。',
      );
    });

    test('lib/ 全域の host サフィックス判定が host_allowlist.dart のみにある', () {
      final hostSuffixJudgment = RegExp(r'host\.endsWith\(');
      final offenders = <String>[];
      final files = Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'));
      for (final f in files) {
        if (isCanonicalHostAllowlistFile(f.path)) continue;
        if (hostSuffixJudgment.hasMatch(f.readAsStringSync())) {
          offenders.add(f.path);
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'CRITICAL: host サフィックス判定（host.endsWith）のコピペが '
            'host_allowlist.dart 以外に存在する: $offenders\n'
            '判定強化が片側にしか入らない修正漏れ脆弱性の温床のため、'
            '共通ヘルパー経由に統合すること（3 つ目の増殖も同様に禁止）。',
      );
    });
  });

  // TDD Red フェーズ（Cycle 66: 除外述語の完全一致化）
  //
  // 受け入れ条件: 走査除外は正規パス lib/utils/host_allowlist.dart の
  // 完全一致 1 件のみ。名前を流用した別パス（lib/myutils/... や
  // lib/foo/utils/...）に host サフィックス判定をコピペしてもガードを
  // すり抜けられないこと。
  group('Cycle 66 走査除外述語は正規ヘルパーパスの完全一致のみ許す', () {
    test('正規パス lib/utils/host_allowlist.dart のとき 除外対象になる', () {
      expect(
        isCanonicalHostAllowlistFile('lib/utils/host_allowlist.dart'),
        isTrue,
        reason: '唯一の正規ヘルパー本体は走査から除外する。',
      );
    });

    test('ドット境界なし類似パス lib/myutils/host_allowlist.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalHostAllowlistFile('lib/myutils/host_allowlist.dart'),
        isFalse,
        reason: 'CRITICAL: endsWith 比較だと "myutils" が "utils" 接尾辞に '
            '一致して除外され、名前流用ディレクトリへの host.endsWith コピペが '
            'ガードを素通りする。完全一致比較に修正すること。',
      );
    });

    test('深いネストの lib/foo/utils/host_allowlist.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalHostAllowlistFile('lib/foo/utils/host_allowlist.dart'),
        isFalse,
        reason: 'CRITICAL: 任意の親ディレクトリ配下の utils/host_allowlist.dart '
            'が一律除外されると、正規ヘルパーと同名のコピペ増殖を検出できない。',
      );
    });

    test('正規ディレクトリ内の別名 lib/utils/host_allowlist_v2.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalHostAllowlistFile('lib/utils/host_allowlist_v2.dart'),
        isFalse,
        reason: '正規ヘルパーの隣に置いた別名ファイルは走査対象（境界値の固定）。',
      );
    });
  });
}
