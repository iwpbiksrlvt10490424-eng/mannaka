// TDD Red フェーズ（Cycle 67: バージョン表示整合の静的回帰ガード）
//
// 背景:
//   CLAUDE.md 必須ルール「リリース版の判断（iOS）」
//   「`pubspec.yaml` だけでなくハードコードされた版表示も連動更新する」
//   の機械検査がゼロで、v1.0.11 リリース準備でも手動同期コミット（f0614fe）が
//   必要だった。忘れれば旧バージョン表示のまま審査提出になる実害の前科がある。
//
// 現状（2026-06-11 裏取り済み）:
//   pubspec.yaml:19                       version: 1.0.11+1
//   lib/screens/settings_screen.dart:547  _InfoItem(label: 'バージョン', value: '1.0.11')
//   版表示リテラル（label: 'バージョン'）は lib/ 全域でこの 1 箇所のみ。
//
// 本テストの責務:
//   [1] pubspec.yaml の version: を MAJOR.MINOR.PATCH+BUILD として解析できること
//       （解析不能のまま PASS させると偽グリーンになるため、形式逸脱は fail）
//   [2] settings_screen.dart の版表示リテラルを抽出できること
//       （表示行が消えた・改名された場合に黙って PASS しない）
//   [3] 両者の MAJOR.MINOR.PATCH が完全一致すること（本丸の整合ガード）
//   [4] ハードコード版表示が lib/ 全域で settings_screen.dart の 1 箇所のみで
//       あること — 2 箇所目の増殖は同期漏れ箇所の増殖なので遮断する
//
// Red の証明はミューテーション 2 方向で行う（現状は整合済みのため素の状態では
// Green が正しい。判別力の証明として pubspec → 1.0.12+1 / 表示側 → '1.0.10' を
// それぞれ仮変更して Red を確認し、戻す）。
//
// 注意: 実行時取得（package_info_plus）は依存追加＝ユーザー判断のため本 Cycle では
// 扱わない（フォローアップ提案に留める）。本ガードは静的検査のみ。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// pubspec.yaml の内容から表示用バージョン（MAJOR.MINOR.PATCH）を抽出する。
/// `version: 1.0.11+1` → `1.0.11`。行頭 `version:` のみを対象とし、
/// コメント行や他キーの部分一致を拾わない。形式逸脱・欠落は null。
String? extractPubspecDisplayVersion(String pubspecContent) {
  final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)(\+\d+)?\s*$', multiLine: true)
      .firstMatch(pubspecContent);
  return m?.group(1);
}

/// settings_screen.dart のソースから版表示リテラルを抽出する。
/// `_InfoItem(label: 'バージョン', value: '1.0.11')` の value 部。
/// 表示行が存在しない場合は null（ガードを fail させる）。
String? extractSettingsDisplayVersion(String source) {
  final m = RegExp("label: 'バージョン', value: '([^']+)'").firstMatch(source);
  return m?.group(1);
}

// Cycle 66 の教訓: lib/ 全域走査の除外述語は完全一致パス比較で書く。
// endsWith だと lib/myscreens/settings_screen.dart 等の名前流用パスまで
// 除外され、版表示コピペの増殖をガード自身が見逃す。
bool isCanonicalVersionDisplayFile(String path) =>
    path == 'lib/screens/settings_screen.dart';

const _versionLabelPattern = "label: 'バージョン'";

List<File> _allLibDartFiles() {
  final dir = Directory('lib');
  if (!dir.existsSync()) {
    fail('lib/ が存在しません（ディレクトリ非存在のまま PASS させると偽グリーン）');
  }
  return dir
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
}

void main() {
  group('Cycle 67 バージョン表示整合ガード — 抽出ロジックの境界値', () {
    test('version: 1.0.11+1 形式のとき MAJOR.MINOR.PATCH を抽出できる', () {
      expect(extractPubspecDisplayVersion('version: 1.0.11+1'), '1.0.11');
    });

    test('BUILD 番号なし version: 1.0.11 のとき も MAJOR.MINOR.PATCH を抽出できる', () {
      // pubspec として合法な形式は受理する（+BUILD 必須の検査は別テストで行う）
      expect(extractPubspecDisplayVersion('version: 1.0.11'), '1.0.11');
    });

    test('version: 行が欠落しているとき null になる', () {
      expect(extractPubspecDisplayVersion('name: mannaka\n'), isNull);
    });

    test('コメントアウトされた # version: 行のとき 抽出対象にならない', () {
      expect(extractPubspecDisplayVersion('# version: 9.9.9+9\n'), isNull);
    });

    test('2 桁に満たない不正形式 version: 1.0 のとき null になる', () {
      expect(extractPubspecDisplayVersion('version: 1.0\n'), isNull);
    });

    test('版表示リテラルを含むソースのとき value を抽出できる', () {
      expect(
        extractSettingsDisplayVersion(
            "_InfoItem(label: 'バージョン', value: '1.0.11'),"),
        '1.0.11',
      );
    });

    test('版表示リテラルが存在しないソースのとき null になる', () {
      expect(extractSettingsDisplayVersion("_InfoItem(label: 'ビルド')"), isNull);
    });
  });

  group('Cycle 67 走査除外述語は正規パスの完全一致のみ許す', () {
    test('正規パス lib/screens/settings_screen.dart のとき 除外対象になる', () {
      expect(
        isCanonicalVersionDisplayFile('lib/screens/settings_screen.dart'),
        isTrue,
        reason: '唯一の正規版表示ファイルは「1箇所のみ」検査の基準点として扱う。',
      );
    });

    test('名前流用パス lib/myscreens/settings_screen.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalVersionDisplayFile('lib/myscreens/settings_screen.dart'),
        isFalse,
        reason: 'CRITICAL: endsWith 比較だと名前流用ディレクトリへの版表示コピペが '
            'ガードを素通りする（Cycle 66 と同型の穴）。完全一致比較で実装すること。',
      );
    });

    test('深いネストの lib/foo/screens/settings_screen.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalVersionDisplayFile('lib/foo/screens/settings_screen.dart'),
        isFalse,
      );
    });

    test('正規ディレクトリ内の別名 lib/screens/settings_screen_v2.dart のとき 除外対象にならない', () {
      expect(
        isCanonicalVersionDisplayFile('lib/screens/settings_screen_v2.dart'),
        isFalse,
        reason: '正規ファイルの隣に置いた別名ファイルは走査対象（境界値の固定）。',
      );
    });
  });

  group('Cycle 67 実ファイルのバージョン表示整合ガード', () {
    test('pubspec.yaml の version: が MAJOR.MINOR.PATCH+BUILD 形式のとき 解析できる', () {
      final pubspec = File('pubspec.yaml');
      expect(pubspec.existsSync(), isTrue, reason: 'pubspec.yaml が存在しません');

      final content = pubspec.readAsStringSync();
      final display = extractPubspecDisplayVersion(content);
      expect(
        display,
        isNotNull,
        reason: 'pubspec.yaml の version: を MAJOR.MINOR.PATCH(+BUILD) として '
            '解析できません。Versioning ルール（Semantic Versioning）逸脱か、'
            '本ガードの正規表現の更新漏れ。',
      );
      expect(
        RegExp(r'^version:\s*\d+\.\d+\.\d+\+\d+\s*$', multiLine: true)
            .hasMatch(content),
        isTrue,
        reason: 'CLAUDE.md Versioning ルール: `MAJOR.MINOR.PATCH+BUILD` 形式で '
            '一元管理する。+BUILD が欠落しています。',
      );
    });

    test('settings_screen.dart に版表示リテラルが存在するとき 値を抽出できる', () {
      final file = File('lib/screens/settings_screen.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} が存在しません');

      final value = extractSettingsDisplayVersion(file.readAsStringSync());
      expect(
        value,
        isNotNull,
        reason: "版表示リテラル（label: 'バージョン', value: '...'）が "
            'settings_screen.dart から消えています。表示を削除・改名した場合は '
            '本ガードも同じ commit で更新すること（黙殺による偽グリーン防止）。',
      );
    });

    test('pubspec.yaml と settings_screen.dart の版表示が一致するとき PASS する', () {
      final pubspecVersion =
          extractPubspecDisplayVersion(File('pubspec.yaml').readAsStringSync());
      final displayVersion = extractSettingsDisplayVersion(
          File('lib/screens/settings_screen.dart').readAsStringSync());

      expect(
        displayVersion,
        pubspecVersion,
        reason: 'バージョン表示の同期漏れ。CLAUDE.md 必須ルール: pubspec.yaml だけ'
            'でなくハードコードされた版表示も連動更新する。\n'
            '  pubspec.yaml         : $pubspecVersion\n'
            '  settings_screen.dart : $displayVersion\n'
            'settings_screen.dart の _InfoItem(label: \'バージョン\') の value を '
            'pubspec の MAJOR.MINOR.PATCH に合わせること。',
      );
    });

    test('ハードコード版表示が lib/ 全域で settings_screen.dart の 1 箇所のみのとき PASS する', () {
      final offenders = <String>[];
      var canonicalCount = 0;

      for (final f in _allLibDartFiles()) {
        final count =
            _versionLabelPattern.allMatches(f.readAsStringSync()).length;
        if (count == 0) continue;
        if (isCanonicalVersionDisplayFile(f.path)) {
          canonicalCount = count;
        } else {
          offenders.add('${f.path}（$count 箇所）');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'ハードコード版表示が settings_screen.dart 以外に増殖しています: '
            '$offenders\n'
            '版表示の箇所が増えるほど同期漏れリスクが増殖するため、表示は 1 箇所に'
            '限定する（追加が必要なら本ガードの更新とセットで行うこと）。',
      );
      expect(
        canonicalCount,
        1,
        reason: 'settings_screen.dart 内の版表示は 1 箇所のみであること'
            '（現在 $canonicalCount 箇所）。同一ファイル内の重複も同期漏れの温床。',
      );
    });
  });
}
