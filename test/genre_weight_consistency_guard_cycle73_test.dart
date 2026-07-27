// 守護テスト（Cycle 73: ジャンル別ランキング重みの整合性回帰ガード）
//
// 背景（footgun）:
//   scoreRestaurants の genre-aware tuning は【2 ファイルの 2 マップ】が
//   同一の正準カテゴリ文字列で一致することに暗黙依存する:
//     (A) lib/services/hotpepper_service.dart の _genreToCategory(code, name)
//         … Hotpepper ジャンルコード(G0xx) → 正準カテゴリ文字列 を産出する
//     (B) lib/services/midpoint_service.dart の _genreWeights(category)
//         … その正準カテゴリ文字列で switch して 6軸重みを傾斜させる
//   (B) が特別扱い（非 default）するカテゴリ文字列は、必ず (A) が産出できる
//   文字列でなければならない。さもなくば (B) の case は永遠に一致せず、
//   genre tuning が【無言で default に落ちる】。
//
//   今は整合しているが、片方の case 文字列を改名（例: 'カフェ'→'喫茶' や
//   'カフェ'→'Cafe'）すると、コンパイルは通り flutter analyze も 0 issues の
//   まま、製品コア価値「ベストなお店を自動提案」が静かに劣化する。
//   security 系の静的ガードとは別カテゴリの【product-logic 正しさ回帰ガード】。
//
// 不変条件（本テストが凍結する契約）:
//   tuned(_genreWeights の非 default case 集合) ⊆ producible(_genreToCategory の
//   literal 産出集合)。
//   この部分集合関係は【どちら側の改名でも】崩れる:
//     - (A) 側で 'カフェ'→'喫茶' に改名 → 'カフェ' が producible から消え、
//       (B) の 'カフェ' tuned が producible に無くなる → 検知
//     - (B) 側で 'カフェ'→'Cafe' に改名 → 'Cafe' tuned が producible に無い → 検知
//
// 設計判断:
//   - lib/ の 2 メソッドは private（_genreToCategory / _genreWeights）。
//     behavioral テストには @visibleForTesting 露出が要るが、PM 方針は
//     「露出は最小限・現状は正しい＝凍結のみ」。そこで既存リポ idiom である
//     【ソースパース型ガード】（card_image_source_guard_test 等）に倣い、
//     lib への露出ゼロで不変条件を機械担保する。
//   - 抽出失敗（メソッド改名・switch 撤去等）は fail-close する。空集合のまま
//     PASS させると「壊れたのに合格」の偽グリーンになるため（CLAUDE.md
//     「失敗の偽装も同罪」）。
//
// Red について（正直な申し送り）:
//   本タスクは「現状の整合を凍結する回帰ガード新設」であり、現コードは整合済み。
//   よって本テストは現コードで【GREEN】になる（追加すべき実装は無い）。
//   テストの判別力（Red になり得ること）は、tdd_tests.md に記載の mutation 実験
//   （片側カテゴリ文字列を一時改名 → 本テストが FAIL → 復元）で実証する。
//   偽の Red を捏造しない。

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _hotpepperPath = 'lib/services/hotpepper_service.dart';
const _midpointPath = 'lib/services/midpoint_service.dart';

/// path が無ければ fail（非存在のまま PASS させると偽グリーン）。
String _read(String path) {
  final f = File(path);
  if (!f.existsSync()) {
    fail('$path が存在しません。（非存在のまま PASS させると偽グリーンになります）');
  }
  return f.readAsStringSync();
}

/// startAnchor 〜 endAnchor の半開区間を切り出す。アンカーが無い／順序が逆なら
/// fail-close（抽出失敗を PASS にすると偽グリーン）。
String _slice(String src, String startAnchor, String endAnchor) {
  final s = src.indexOf(startAnchor);
  if (s < 0) {
    fail('開始アンカー "$startAnchor" が見つかりません。\n'
        'メソッドのシグネチャが変わった可能性があります。'
        '抽出失敗を PASS にすると偽グリーンになるため fail します。');
  }
  final e = src.indexOf(endAnchor, s);
  if (e < 0) {
    fail('終了アンカー "$endAnchor" が開始位置以降に見つかりません。\n'
        'メソッド構成が変わった可能性があります。'
        '抽出失敗を PASS にすると偽グリーンになるため fail します。');
  }
  return src.substring(s, e);
}

final _quoted = RegExp(r"'([^']*)'");

/// 1 行から '...' リテラルを全て取り出す。
List<String> _quotedIn(String line) =>
    _quoted.allMatches(line).map((m) => m.group(1)!).toList();

/// _genreWeights(category) の switch から「非 default の case カテゴリ文字列」を抽出。
/// 各 `=>` 行の【左辺】（パターン側）の '...' を集める。`_ =>`（default）は除外。
/// 例: `'フレンチ' || 'イタリアン' => [...]` → {フレンチ, イタリアン}
Set<String> _tunedCategories(String midpointSrc) {
  final slice = _slice(
    midpointSrc,
    'static List<double> _genreWeights(String category) {',
    'static List<double> _applySceneParticipantWeights',
  );
  final result = <String>{};
  for (final line in const LineSplitter().convert(slice)) {
    final idx = line.indexOf('=>');
    if (idx < 0) continue;
    final left = line.substring(0, idx);
    if (left.trim() == '_') continue; // default は除外
    result.addAll(_quotedIn(left));
  }
  return result;
}

/// _genreToCategory(code, name) の switch から「literal 産出カテゴリ文字列」を抽出。
/// 各 `=>` 行の【右辺】（産出側）の '...' を集める。`_ =>`（name 由来の動的 default）
/// は literal を持たないため自然に除外される。左辺のコード('G0xx')は右辺抽出で混入しない。
Set<String> _producibleCategories(String hotpepperSrc) {
  final slice = _slice(
    hotpepperSrc,
    'static String _genreToCategory(String code, String name) =>',
    'static int _budgetCodeToAvg',
  );
  final result = <String>{};
  for (final line in const LineSplitter().convert(slice)) {
    final idx = line.indexOf('=>');
    if (idx < 0) continue;
    final left = line.substring(0, idx);
    if (left.trim() == '_') continue; // 動的 default は除外
    final right = line.substring(idx + 2);
    result.addAll(_quotedIn(right));
  }
  return result;
}

void main() {
  late Set<String> tuned;
  late Set<String> producible;

  setUp(() {
    tuned = _tunedCategories(_read(_midpointPath));
    producible = _producibleCategories(_read(_hotpepperPath));
  });

  group('Cycle 73 [AC1] genre tuning の到達性（tuned ⊆ producible）', () {
    test('[AC1-1] _genreWeights の調整対象カテゴリは全て _genreToCategory が産出できる', () {
      final unreachable = tuned.difference(producible);
      expect(
        unreachable,
        isEmpty,
        reason: '_genreWeights が特別扱いする次のカテゴリ文字列が、_genreToCategory の '
            '産出集合に存在しません:\n  $unreachable\n\n'
            'これらの case は永遠に一致せず、genre tuning が【無言で default に落ち】、'
            'ランキング品質が静かに劣化します。\n'
            '原因の典型: どちらか一方のカテゴリ文字列を改名したのに、もう一方を'
            '追従させ忘れた（CLAUDE.md「仕様変更は波及を一括修正」）。\n'
            '  (A) $_hotpepperPath … _genreToCategory の産出文字列\n'
            '  (B) $_midpointPath … _genreWeights の case 文字列\n'
            '両者は同一の正準カテゴリ文字列で一致させること。',
      );
    });
  });

  group('Cycle 73 [AC2] 抽出の健全性（fail-close／偽グリーン防止）', () {
    test('[AC2-1] _genreWeights から非 default の調整カテゴリを 1 件以上抽出できる', () {
      expect(
        tuned,
        isNotEmpty,
        reason: '_genreWeights の switch から case カテゴリを 1 件も抽出できませんでした。\n'
            'メソッド改名・switch 撤去・default 一本化など、抽出ロジックが現実と'
            'ズレた可能性があります。空集合だと AC1 の部分集合判定が無条件 PASS に'
            'なる（偽グリーン）ため、抽出健全性を別途担保します。',
      );
    });

    test('[AC2-2] _genreToCategory から literal 産出カテゴリを 1 件以上抽出できる', () {
      expect(
        producible,
        isNotEmpty,
        reason: '_genreToCategory の switch から literal 産出カテゴリを 1 件も抽出'
            'できませんでした。\nメソッド改名・switch 撤去など抽出ロジックのズレが'
            '疑われます。空集合だと AC1 が誤検知（全 tuned を unreachable 扱い）する'
            'ため、抽出健全性を別途担保します。',
      );
    });
  });

  group('Cycle 73 [AC3] 現状の正準カテゴリ集合を凍結（意図せぬ増減を検知）', () {
    test('[AC3-1] _genreWeights の調整対象カテゴリは現状の 8 種に一致する', () {
      // PM 方針「現状は正しい＝凍結のみ」。tuned 集合をスナップショット固定し、
      // 改名・追加・削除いずれの編集も一度ここで気付けるようにする（部分集合判定
      // だけでは「カテゴリの sile な消失」を見逃すため）。意図的な変更時は本
      // 期待値も同 commit で更新すること。
      const expected = {
        '居酒屋', 'カフェ', '焼肉', 'バー', 'フレンチ', 'イタリアン', '和食', '韓国料理',
      };
      expect(
        tuned,
        equals(expected),
        reason: '_genreWeights の調整対象カテゴリ集合が凍結値と一致しません。\n'
            '  現在: $tuned\n  凍結: $expected\n'
            '意図した変更なら、本期待値・_genreToCategory 側の整合・関連テストを'
            '同一 commit で更新すること（CLAUDE.md「仕様変更は波及を一括修正」）。',
      );
    });
  });
}
