// Cycle 79: バージョン表示整合ガードを support_screen へ拡張する静的回帰ガード
//
// 背景（5-why 根因）:
//   Cycle 67 のガード（release_version_display_consistency_test.dart）は
//   settings_screen.dart の `_InfoItem(label: 'バージョン', value: '...')` 形式
//   1 箇所しか照合していなかった。しかし版表示は support_screen.dart にも
//   存在し（line 157 `'バージョン 1.0.12'` のプレーン文字列）、こちらは
//   Cycle 67 の正規表現（label: 'バージョン', value:）に構文的にマッチしない。
//   結果、support 側の版ドリフトを既存ガードが永久に見逃す穴があった
//   （QA Cycle 79 が指摘した本丸の欠落）。
//
//   実害シナリオ: pubspec を bump → settings だけ手動同期 → support は
//   旧版表示のまま審査提出。「ハードコード版表示も連動更新する」（CLAUDE.md
//   必須ルール「リリース版の判断」）が support に対して機械検査ゼロだった。
//
// 本テストの責務:
//   [A] support_screen.dart のプレーン文字列版表示 `'バージョン X.Y.Z'` を
//       抽出できること（settings 形式とは別フォーマット）。
//   [B] support の版表示が pubspec の MAJOR.MINOR.PATCH と一致すること。
//   [C] pubspec / settings / support の三者が完全一致すること（本丸）。
//   [D] 版番号付き版表示（`バージョン` と `\d+\.\d+\.\d+` を同一行に持つ行）が
//       lib/ 全域で正規 2 ファイル（settings, support）のみに存在すること。
//       3 箇所目の増殖＝同期漏れ箇所の増殖なので遮断する。
//
// 抽出ロジックがコンバージョン / OSバージョン 等の非版表示を誤検出しないこと
// を境界値テストで固定する（policy_screen / analytics_service に存在する）。
//
// Red の証明（重要 — 偽グリーン回避）:
//   現状リポジトリは pubspec / settings / support がすべて 1.0.12 で整合して
//   いるため、素の状態では本ガードは Green が正しい（Cycle 67 と同方針）。
//   判別力は support_screen.dart:157 を誤った版（例: 1.0.10）へ一時改変し、
//   [B][C] が Red になることをミューテーションで実証する（tdd_tests.md 参照）。
//   実行時取得（package_info_plus）は依存追加＝ユーザー判断のため扱わない。

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// pubspec.yaml の version: 行から表示用バージョン（MAJOR.MINOR.PATCH）を抽出。
/// `version: 1.0.13+1` → `1.0.13`。形式逸脱・欠落・コメント行は null。
String? extractPubspecDisplayVersion(String pubspecContent) {
  final m = RegExp(r'^version:\s*(\d+\.\d+\.\d+)(\+\d+)?\s*$', multiLine: true)
      .firstMatch(pubspecContent);
  return m?.group(1);
}

/// settings_screen.dart の `_InfoItem(label: 'バージョン', value: '...')` から
/// value を抽出。表示行が無い場合は null（ガードを fail させる）。
String? extractSettingsDisplayVersion(String source) {
  final m = RegExp("label: 'バージョン', value: '([^']+)'").firstMatch(source);
  return m?.group(1);
}

/// support_screen.dart のプレーン文字列版表示 `'バージョン X.Y.Z'` から
/// MAJOR.MINOR.PATCH を抽出。`バージョン` 直後に空白（半角/全角）を挟んで
/// 版番号が続く形式のみを対象とし、コンバージョン / OSバージョン 等の
/// 非版表示は版番号が隣接しないため拾わない。表示が無い場合は null。
String? extractSupportDisplayVersion(String source) {
  final m =
      RegExp(r'バージョン[ 　]+(\d+\.\d+\.\d+)').firstMatch(source);
  return m?.group(1);
}

// Cycle 66 の教訓: 正規ファイル判定は完全一致パス比較で書く。endsWith だと
// 名前流用パス（lib/myscreens/...）への版表示コピペをガードが見逃す。
const _canonicalVersionDisplayFiles = <String>{
  'lib/screens/settings_screen.dart',
  'lib/screens/support_screen.dart',
};

bool isCanonicalVersionDisplayFile(String path) =>
    _canonicalVersionDisplayFiles.contains(path);

/// 「版番号付き版表示」= `バージョン` と `\d+\.\d+\.\d+` を同一行に持つ行。
/// settings(`...バージョン', value: '1.0.13'`) と support(`バージョン 1.0.13`)
/// の両形式を形式非依存で捕捉し、コンバージョン/OSバージョン（版番号非隣接）
/// は除外する。
bool _lineIsVersionDisplay(String line) =>
    line.contains('バージョン') &&
    RegExp(r'\d+\.\d+\.\d+').hasMatch(line);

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

/// パス区切りを OS 非依存に正規化（Windows の \ を / に）。
String _normalize(String path) => path.replaceAll(r'\', '/');

void main() {
  group('Cycle 79 support 版表示抽出 — 境界値', () {
    test('プレーン文字列 バージョン 1.0.13 のとき 版番号を抽出できる', () {
      expect(extractSupportDisplayVersion("'バージョン 1.0.13',"), '1.0.13');
    });

    test('全角スペース区切り バージョン　1.0.13 のとき も抽出できる', () {
      expect(extractSupportDisplayVersion('バージョン　1.0.13'), '1.0.13');
    });

    test('コンバージョン（版番号非隣接）のとき null になる', () {
      // policy_screen / analytics_service に存在する非版表示の誤検出を防ぐ
      expect(
        extractSupportDisplayVersion('最終的なコンバージョン（decision_logs）'),
        isNull,
      );
    });

    test('OSバージョン等の文中表現のとき null になる', () {
      expect(
        extractSupportDisplayVersion('端末種別、OSバージョン、クラッシュ情報等'),
        isNull,
      );
    });

    test('版表示が存在しないソースのとき null になる', () {
      expect(extractSupportDisplayVersion('よくある質問'), isNull);
    });

    test('settings 形式（value 区切り）は support 抽出器では拾わない', () {
      // 抽出器の責務分離: support 抽出器は settings 形式を誤って拾わない
      expect(
        extractSupportDisplayVersion("label: 'バージョン', value: '1.0.13'"),
        isNull,
      );
    });
  });

  group('Cycle 79 正規ファイル判定は完全一致のみ許す', () {
    test('lib/screens/support_screen.dart のとき 正規対象になる', () {
      expect(isCanonicalVersionDisplayFile('lib/screens/support_screen.dart'),
          isTrue);
    });

    test('lib/screens/settings_screen.dart のとき 正規対象になる', () {
      expect(isCanonicalVersionDisplayFile('lib/screens/settings_screen.dart'),
          isTrue);
    });

    test('名前流用パス lib/myscreens/support_screen.dart のとき 正規対象にならない', () {
      expect(isCanonicalVersionDisplayFile('lib/myscreens/support_screen.dart'),
          isFalse,
          reason: 'CRITICAL: endsWith 比較だと名前流用ディレクトリへの版表示コピペが '
              'ガードを素通りする（Cycle 66 と同型の穴）。完全一致で実装すること。');
    });
  });

  group('Cycle 79 実ファイルの三者整合ガード', () {
    test('support_screen.dart に版表示が存在するとき 値を抽出できる', () {
      final file = File('lib/screens/support_screen.dart');
      expect(file.existsSync(), isTrue, reason: '${file.path} が存在しません');

      final value = extractSupportDisplayVersion(file.readAsStringSync());
      expect(
        value,
        isNotNull,
        reason: "support_screen.dart のプレーン文字列版表示（'バージョン X.Y.Z'）が "
            '消えています。表示を削除・改名した場合は本ガードも同じ commit で '
            '更新すること（黙殺による偽グリーン防止）。',
      );
    });

    test('support_screen.dart の版表示が pubspec と一致するとき PASS する', () {
      final pubspecVersion =
          extractPubspecDisplayVersion(File('pubspec.yaml').readAsStringSync());
      final supportVersion = extractSupportDisplayVersion(
          File('lib/screens/support_screen.dart').readAsStringSync());

      expect(
        supportVersion,
        pubspecVersion,
        reason: 'バージョン表示の同期漏れ（support_screen）。CLAUDE.md 必須ルール: '
            'pubspec.yaml だけでなくハードコードされた版表示も連動更新する。\n'
            '  pubspec.yaml        : $pubspecVersion\n'
            '  support_screen.dart : $supportVersion\n'
            'support_screen.dart の \'バージョン X.Y.Z\' を pubspec の '
            'MAJOR.MINOR.PATCH に合わせること。',
      );
    });

    test('pubspec / settings / support の三者が完全一致するとき PASS する', () {
      final pubspecVersion =
          extractPubspecDisplayVersion(File('pubspec.yaml').readAsStringSync());
      final settingsVersion = extractSettingsDisplayVersion(
          File('lib/screens/settings_screen.dart').readAsStringSync());
      final supportVersion = extractSupportDisplayVersion(
          File('lib/screens/support_screen.dart').readAsStringSync());

      expect(
        {pubspecVersion, settingsVersion, supportVersion},
        hasLength(1),
        reason: '版表示が三者で不一致です（いずれかの同期漏れ）。\n'
            '  pubspec.yaml         : $pubspecVersion\n'
            '  settings_screen.dart : $settingsVersion\n'
            '  support_screen.dart  : $supportVersion\n'
            '3 箇所すべてを pubspec の MAJOR.MINOR.PATCH に揃えること。',
      );
    });
  });

  group('Cycle 79 版番号付き版表示は正規 2 ファイルのみに存在する', () {
    test('版番号付き版表示を含むファイルが {settings, support} のみのとき PASS する', () {
      final offenders = <String>[];
      final found = <String>{};

      for (final f in _allLibDartFiles()) {
        final path = _normalize(f.path);
        final hasVersionDisplay =
            f.readAsStringSync().split('\n').any(_lineIsVersionDisplay);
        if (!hasVersionDisplay) continue;
        if (isCanonicalVersionDisplayFile(path)) {
          found.add(path);
        } else {
          offenders.add(path);
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: '版番号付き版表示が正規 2 ファイル以外に増殖しています: $offenders\n'
            '版表示の箇所が増えるほど同期漏れリスクが増殖する。追加が必要なら '
            '_canonicalVersionDisplayFiles の更新とセットで行うこと。',
      );
      expect(
        found,
        _canonicalVersionDisplayFiles,
        reason: '正規版表示ファイルのいずれかから版表示が消えています（または '
            '検出漏れ）。settings / support の双方に版表示が存在し本ガードで '
            '照合されることを保証する。検出: $found',
      );
    });
  });
}
