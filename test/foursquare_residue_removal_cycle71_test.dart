// TDD Red フェーズ（Cycle 71: Foursquare 全廃の残骸ゼロ化 ＋ home-redesign 保全）
//
// 背景:
//   Foursquare Places API は既に全廃済み（ポリシー第3条節削除・
//   restaurant_detail_screen の _fetchFoursquaryPhotos 撤去は commit eda9719 で
//   コミット済み）。しかし「機能削除はキーワードを 1 ワードずつ grep して残骸を
//   全部消してから commit」（CLAUDE.md）に反し、lib/ に dead 残骸が残存している。
//
//   PM は残骸を 2 箇所（api_config.dart:9 / restaurant.dart:84）と見積もったが、
//   忖度なく全域 grep した結果【3 箇所】である:
//     (1) lib/config/api_config.dart:9
//         `static final String foursquareApiKey = Secrets.foursquareApiKey;`
//         — lib/ 全域で呼び出しゼロの dead getter（CLAUDE.md「呼出ゼロは即削除」）
//     (2) lib/models/restaurant.dart:84
//         sourceApi の doc コメントに `'foursquare'` が列挙されたまま
//     (3) lib/screens/restaurant_detail_screen.dart:66
//         削除記録コメントが `_fetchPhotosByFoursquareCross` と削除済み概念名を保持
//   ※ 過去サイクル（Cycle 13/68/69）の削除済み機能の前例に倣い、
//     コメント中のキーワードも「残骸」として全廃対象とする。
//     （本ファイルでは削除済み機能名を literal で列挙しない。test/ 全域の
//       残骸ゼロを機械担保する既存ガードを、本コメント自身が破らないため。）
//
// 受け入れ条件（テスト対応）:
//   AC1: api_config.dart から foursquareApiKey getter を削除（Secrets 非参照）
//   AC2: lib/ 全域（secrets 系は除く ＝ AC1「secrets 非接触」を尊重）に
//        "foursquare"（大小無視）の出現がゼロ
//   AC2T: test/ 側の残骸も忖度なく全域 grep した結果、前サイクルの手修正
//         （reason 文言 ×3）が【取りこぼした残骸】を発見:
//         test/ios_config/privacy_manifest_collected_data_test.dart の
//         doc コメント冒頭（旧 AC#5・旧 Engineer 指示#2）が、いまだ
//         「プライバシーポリシーに Foursquare API が記載されている／第3条に
//          Foursquare を追加」と要求している。同ファイルの live テストは逆に
//         「Foursquare が規約に残っていない」ことを検証しており、doc コメントと
//         実装が真っ向から矛盾する（CLAUDE.md「コメントと実装を一致させる」）。
//         ※ test/ への blanket "foursquare" grep ガードは採れない — 同ファイルの
//           正当な否定テスト（未使用 Foursquare が規約に残っていないことの確認）が
//           literal "Foursquare" を必要とするため壊れる。そこで「Foursquare を
//           能動的に存在要求する旧記述」のみを精密にガードする。
//   AC3: ポリシー・規約 改定日 6/17 の退行防止
//        → 既存 test/screens/policy_screen_revision_date_test.dart（C1〜C7）が
//          プライバシーポリシー＋利用規約 双方の 2026年6月17日 を既に機械担保。
//          Cycle 70 で改定日固定は同ファイル 1 本に収束済みのため、本ファイルで
//          重複させない（DRY / 偽の二重ガード防止）。本ファイルでは「その正規
//          ガードが消されていないこと」のみメタ確認する。
//   AC4: 設定ホーム駅タイルのタップ → _pickHomeStation 契約
//        （commit eda9719 で実装済み。本テストは退行防止の characterization）
//
// 除外の根拠（secrets 系）:
//   lib/config/secrets.dart（gitignore 済・実キー）/ secrets.dart.example
//   （テンプレート）は CLAUDE.md「APIキー・secrets を直接読み書きしない」かつ
//   AC1「secrets 非接触」によりスコープ外。AC2 ガードからは除外する。
//   ※ secrets.dart.example の foursquareApiKey プレースホルダ残存は
//     ユーザー判断のフォローアップ（本サイクルでは触らない）。
//
// Engineer への実装依頼は team/workspace/tdd_tests.md を参照。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// path が存在しなければ fail（ファイル非存在のまま PASS させると偽グリーン）。
String _read(String path) {
  final file = File(path);
  if (!file.existsSync()) {
    fail('$path が存在しません。（ファイル非存在のまま PASS させると偽グリーンになります）');
  }
  return file.readAsStringSync();
}

/// secrets 系（gitignore 済の実キー＋テンプレート）は AC1「secrets 非接触」により
/// AC2 ガードのスコープ外。完全一致で除外する（前例 cycle66/68/69 に倣い endsWith
/// ではなく正規パス一致）。
bool _isSecretsFile(String path) =>
    path == 'lib/config/secrets.dart' ||
    path == 'lib/config/secrets.dart.example';

/// 設定画面ソースから「ホーム駅タイル」だけを安定アンカーで切り出す。
///
/// 偽グリーン対策（Cycle 72 / Critic ISSUE-1）:
///   Icons.train_rounded / Icons.chevron_right_rounded は
///     - ホーム駅タイル（本スライス内）
///     - 末尾の Nav 行（chevron のみ）
///   の【複数系統】に存在する。ファイル全体への contains だと、ホーム駅タイルから
///   両アイコンが消えても他系統のヒットで PASS してしまう（偽グリーン）。
///   そこでホーム駅タイル区間だけに限定して不変条件を検査する。
///
///   ※ 「よく使う駅」機能は simplify リブランド時に撤去済み。区間終端アンカーは
///   ホーム駅タイル直後の次セクション `_SectionLabel('友だちに教える')` に更新した。
///
/// 区間境界（行番号非依存・テキストアンカー）:
///   開始: `onTap: () => _pickHomeStation(context, ref)`（ホーム駅 InkWell の配線。
///         AC4-1 が別途担保。method 定義 `_pickHomeStation(BuildContext ...` とは
///         シグネチャが異なるため一意）
///   終了: `_SectionLabel('友だちに教える')`（ホーム駅タイル直後の次セクション）
///
/// どちらかのアンカーが無い／順序が逆なら fail()。抽出失敗を PASS にすると
/// 「区間が取れなかったから空でも合格」という新たな偽グリーンを生むため、
/// フェイルクローズする。
String _homeStationTileSlice(String content) {
  const startAnchor = 'onTap: () => _pickHomeStation(context, ref)';
  const endAnchor = "_SectionLabel('友だちに教える')";
  final start = content.indexOf(startAnchor);
  if (start < 0) {
    fail('ホーム駅タイルの開始アンカー "$startAnchor" が見つかりません。\n'
        'home-redesign の onTap 配線（AC4-1）が変わった可能性があります。\n'
        '区間抽出に失敗したまま PASS させると偽グリーンになるため fail します。');
  }
  final end = content.indexOf(endAnchor, start);
  if (end < 0) {
    fail('次セクションの開始アンカー "$endAnchor" が、ホーム駅タイル開始以降に'
        '見つかりません。\nセクション構成が変わった可能性があります。\n'
        '区間抽出に失敗したまま PASS させると偽グリーンになるため fail します。');
  }
  // start..end の半開区間がホーム駅タイル。
  return content.substring(start, end);
}

/// lib 配下の .dart から、大小無視で "foursquare" を含むファイルを行つきで列挙。
List<String> _foursquareOffenders() {
  final offenders = <String>[];
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !_isSecretsFile(f.path));
  for (final f in files) {
    final lines = f.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      if (lines[i].toLowerCase().contains('foursquare')) {
        offenders.add('${f.path}:${i + 1}: ${lines[i].trim()}');
      }
    }
  }
  return offenders;
}

void main() {
  // ══════════════════════════════════════════════════════════════
  // [AC1] api_config.dart の foursquareApiKey getter 削除
  // ══════════════════════════════════════════════════════════════
  group('Cycle 71 [AC1] api_config.dart の foursquareApiKey dead getter 削除', () {
    test('[AC1-1] 呼び出しゼロのとき ApiConfig に foursquareApiKey 宣言が無い', () {
      final content = _read('lib/config/api_config.dart');
      expect(
        content.contains('foursquareApiKey'),
        isFalse,
        reason: 'ApiConfig.foursquareApiKey は lib/ 全域で呼び出しゼロの dead getter。\n'
            'CLAUDE.md「呼出ゼロの関数/Widget は即削除」に従い、宣言（:8 の doc '
            'コメント含む）を削除すること。\n'
            '対象: lib/config/api_config.dart:8-9',
      );
    });

    test('[AC1-2] getter 削除に伴い ApiConfig が Secrets.foursquareApiKey を参照しない', () {
      final content = _read('lib/config/api_config.dart');
      expect(
        content.contains('Secrets.foursquareApiKey'),
        isFalse,
        reason: 'getter 削除後は Secrets.foursquareApiKey への参照も残してはならない。\n'
            'secrets.dart 本体は AC1「secrets 非接触」により変更しない（参照だけ消す）。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [AC2] Foursquare 残骸 0 の全域静的ガード（secrets 系除く）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 71 [AC2] lib/ 全域の Foursquare 残骸ゼロ', () {
    test('[AC2-1] 機能全廃後 lib/（secrets 除く）に "foursquare" の出現がゼロ', () {
      final offenders = _foursquareOffenders();
      expect(
        offenders,
        isEmpty,
        reason: '削除済み機能 Foursquare のキーワードが lib/ に残存しています:\n'
            '${offenders.join('\n')}\n\n'
            'CLAUDE.md「機能削除時はキーワードを 1 ワードずつ grep し残骸を全部消す」。\n'
            '想定残骸（PM 見積り 2 件＋忖度なし grep で発見した 3 件目）:\n'
            '  - lib/config/api_config.dart        : foursquareApiKey getter（AC1）\n'
            '  - lib/models/restaurant.dart        : sourceApi コメントの\n'
            "        \"'hotpepper' | 'foursquare' | 'overpass' | 'mock'\" から foursquare を除去\n"
            '  - lib/screens/restaurant_detail_screen.dart : 削除記録コメントの\n'
            '        _fetchPhotosByFoursquareCross を、Foursquare 名を残さない表現に改める\n'
            '        （例:「外部 Places API による追加写真取得経路」）',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [AC2T] privacy_manifest テストの doc コメント残骸ゼロ（精密ガード）
  //   前サイクルの手修正（reason 文言 ×3）が取りこぼした doc コメント矛盾。
  //   初回は RED（旧 AC#5・旧指示#2 が現存するため）。
  // ══════════════════════════════════════════════════════════════
  group('Cycle 71 [AC2T] privacy_manifest doc コメントの Foursquare 旧記述ゼロ', () {
    const privacyTest =
        'test/ios_config/privacy_manifest_collected_data_test.dart';

    test('[AC2T-1] 旧 AC「プライバシーポリシーに Foursquare API が記載されている」が残っていない', () {
      final content = _read(privacyTest);
      // この記述は Foursquare が規約に「ある」ことを受け入れ条件にしている旧版残骸。
      // 現在の live テスト（「未使用の Foursquare が規約に残っていない」）と矛盾する。
      expect(
        content.contains('Foursquare API が記載されている'),
        isFalse,
        reason: '$privacyTest の doc コメント冒頭に旧 AC#5「プライバシーポリシーに '
            'Foursquare API が記載されている」が残存。\nFoursquare は全廃済みで、同ファイルの '
            'live テストは逆に「規約に残っていない」ことを検証している。\n'
            'doc コメントを現実（例: 「Foursquare がポリシーから削除されている」）に合わせて修正すること。\n'
            '※ 否定テスト本体（content.contains(\'Foursquare\') が isFalse）には触れない。',
      );
    });

    test('[AC2T-2] 旧 Engineer 指示「第3条に Foursquare / Overpass を追加」が残っていない', () {
      final content = _read(privacyTest);
      // Foursquare を能動的に「追加せよ」と指示する旧版残骸。全廃方針と矛盾。
      expect(
        content.contains('Foursquare / Overpass'),
        isFalse,
        reason: '$privacyTest の doc コメントに旧 Engineer 指示#2「第3条に '
            'Foursquare / Overpass を追加」が残存。\nFoursquare は全廃済みのため '
            '「第3条に Overpass を記載」等、Foursquare 名を残さない表現へ修正すること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [AC3] 改定日 6/17 の退行防止（既存正規ガードのメタ確認のみ）
  // ══════════════════════════════════════════════════════════════
  group('Cycle 71 [AC3] 改定日 6/17 ガードの正規化維持', () {
    test('[AC3-1] 改定日固定の唯一の正規ガード（revision_date_test）が存在し続ける', () {
      // Cycle 70 で改定日リテラル固定は policy_screen_revision_date_test.dart に
      // 収束済み。本ファイルで日付リテラルを重複固定すると二重メンテになるため
      // 「正規ガードが消されていないこと」のみ確認する（DRY 維持）。
      expect(
        File('test/screens/policy_screen_revision_date_test.dart').existsSync(),
        isTrue,
        reason: 'プライバシーポリシー＋利用規約の最終改定日 2026年6月17日 を機械担保'
            'する唯一の正規ガードが削除されている。AC3（改定日整合の退行防止）が'
            '無防備になるため復活させること。',
      );
    });
  });

  // ══════════════════════════════════════════════════════════════
  // [AC4] 設定ホーム駅タイル → _pickHomeStation 契約（characterization）
  //   ※ commit eda9719 で実装済み。本群は退行防止のため初回から GREEN。
  // ══════════════════════════════════════════════════════════════
  group('Cycle 71 [AC4] 設定ホーム駅タイルの _pickHomeStation 契約', () {
    test('[AC4-1] ホーム駅タイルのタップが _pickHomeStation(context, ref) を呼ぶ', () {
      final content = _read('lib/screens/settings_screen.dart');
      expect(
        content.contains('onTap: () => _pickHomeStation(context, ref)'),
        isTrue,
        reason: '「あなたの出発駅」タイルの onTap が _pickHomeStation に配線されていない。\n'
            'home-redesign（eda9719）で よく使う駅 と同形の InkWell に統一した契約が崩れている。',
      );
    });

    test('[AC4-2] _pickHomeStation メソッドが定義されている', () {
      final content = _read('lib/screens/settings_screen.dart');
      expect(
        content.contains('Future<void> _pickHomeStation(BuildContext context, WidgetRef ref)'),
        isTrue,
        reason: 'ホーム駅選択ハンドラ _pickHomeStation の定義が見当たらない。',
      );
    });

    test('[AC4-3] _pickHomeStation が StationSearchSheet を開く', () {
      final content = _read('lib/screens/settings_screen.dart');
      expect(
        content.contains('StationSearchSheet('),
        isTrue,
        reason: 'ホーム駅選択は StationSearchSheet（駅検索シート）を開く契約。'
            '別の選択 UI に差し替わると よく使う駅 との一貫性が崩れる。',
      );
    });

    test('[AC4-4] ホーム駅タイル区間に train_rounded + chevron_right_rounded がある', () {
      final content = _read('lib/screens/settings_screen.dart');
      // 偽グリーン対策: ファイル全体ではなく「ホーム駅タイル区間」だけを検査する。
      // 全体 contains だと末尾 Nav 行（同 chevron）のヒットで、ホーム駅から
      // アイコンが消えても PASS してしまう（Cycle 71 Critic ISSUE-1）。
      final tile = _homeStationTileSlice(content);
      expect(tile.contains('Icons.train_rounded'), isTrue,
          reason: 'ホーム駅タイル区間の電車アイコン（Icons.train_rounded）が失われている。\n'
              '区間 = onTap(_pickHomeStation) 〜 _SectionLabel(\'友だちに教える\')。\n'
              '区間外のアイコンは対象外なので、ここが落ちる＝ホーム駅タイル自体の退行。');
      expect(tile.contains('Icons.chevron_right_rounded'), isTrue,
          reason: 'ホーム駅タイル区間の chevron（Icons.chevron_right_rounded）が失われている。\n'
              '区間 = onTap(_pickHomeStation) 〜 _SectionLabel(\'友だちに教える\')。\n'
              '末尾 Nav 行の chevron は区間外なので、ここが落ちる＝ホーム駅タイル自体の退行。');
    });
  });
}
