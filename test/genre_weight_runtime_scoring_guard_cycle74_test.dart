// 守護テスト（Cycle 74: ジャンル別重みの「実行時スコアリング反映」behavioral 回帰ガード）
//
// 背景（footgun・Cycle 73 Critic が W1 として残した未検証領域）:
//   Cycle 73 の静的ガード（genre_weight_consistency_guard_cycle73_test）は
//   「2 ファイルの 2 マップが同一カテゴリ文字列で一致している」ことしか守らない。
//   しかし製品コア価値「ベストなお店を自動提案」は、その先の【実行時配線】に依存する:
//
//     category → _genreWeights(category) → 6 軸重みベクトル → overall スコア
//                                          （midpoint_service.dart:652, :666-673）
//
//   この配線が壊れても（例: scoreRestaurants が _genreWeights の戻り値を使わず
//   ハードコードした重みで合算する／軸インデックスを取り違える／カテゴリ文字列改名で
//   tuned が無言で default に落ちる）、静的ガードは緑のまま・flutter analyze も
//   0 issues のまま、ランキング品質だけが静かに劣化する。
//   → 静的ガードと【直交する】behavioral 回帰ガードで埋める。
//
// 本テストが凍結する契約（runtime invariant）:
//   occasion 未指定・参加者数が補正対象外（3 人）・全フィールド known の条件下では、
//     overall == Σ_i  W(category)[i] * axisScore_i        （penalty == 1.0、clamp 不発）
//   ここで W(category) は _genreWeights のスナップショット（本テスト内に凍結）、
//   axisScore_i は ScoredRestaurant が露出する 6 軸スコアの実測値
//   （access, condition, trust, appeal, planFit, usability の順）。
//
//   axisScore_i は【実測値を読む】ため軸計算式の再実装はしない（軸の独立チューニングに
//   頑健）。検証するのは「どの重みベクトルで合算されたか」＝ genre 配線そのもの。
//
// なぜ凍結値をハードコードするか（lib からパースしない理由）:
//   重みテーブルを lib ソースからパースして expected を作ると、
//   「'カフェ' => を '喫茶' => に改名（カフェが無言で default に落ちる）」変異で
//   expected 側も追従してしまい、actual(default) == expected(default) で見逃す。
//   独立した真実源（凍結スナップショット）でのみ rename-to-default footgun を検知できる。
//   重みを【意図的に】再チューニングする際は、本スナップショットを同一 commit で更新する
//   （CLAUDE.md「仕様変更は波及を一括修正」）。
//
// Red について（正直な申し送り）:
//   本タスクは「現状の正しい配線を凍結する behavioral 回帰ガード新設」であり、現コードは
//   配線済み。よって本テストは現コードで【GREEN】になる（追加すべき lib 実装は無い）。
//   判別力（Red になり得ること）は tdd_tests.md 記載の mutation 実験で実証する
//   （例: _genreWeights(r.category) を固定ベクトルに差し替える / カテゴリ case を改名する
//   → 本テスト FAIL → 復元）。偽の Red は捏造しない。

import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/models/participant.dart';
import 'package:mannaka/models/restaurant.dart';
import 'package:mannaka/models/scored_restaurant.dart';
import 'package:mannaka/services/midpoint_service.dart';

/// _genreWeights の凍結スナップショット（独立した真実源）。
/// 軸順: [access, condition, trust, appeal, planFit, usability]
/// 値・キーを変えるのは「重みを意図的に再チューニングする」ときだけ。その際は
/// midpoint_service.dart:_genreWeights と本テーブルを同一 commit で更新すること。
const Map<String, List<double>> _frozenGenreWeights = {
  '居酒屋': [0.25, 0.15, 0.15, 0.08, 0.17, 0.20],
  'カフェ': [0.18, 0.22, 0.22, 0.22, 0.06, 0.10],
  '焼肉': [0.18, 0.15, 0.20, 0.05, 0.18, 0.24],
  'バー': [0.12, 0.18, 0.18, 0.28, 0.12, 0.12],
  'フレンチ': [0.12, 0.18, 0.24, 0.26, 0.10, 0.10],
  'イタリアン': [0.12, 0.18, 0.24, 0.26, 0.10, 0.10],
  '和食': [0.18, 0.18, 0.26, 0.14, 0.12, 0.12],
  '韓国料理': [0.22, 0.20, 0.18, 0.15, 0.12, 0.13],
};

/// default（switch の `_ =>`）重みベクトル。tuned に無いカテゴリはこれで合算される。
const List<double> _frozenDefaultWeights = [0.18, 0.22, 0.20, 0.15, 0.12, 0.13];

/// 補正乗数が全て 1.0 になる参加者数（==2 や >=5 は _applySceneParticipantWeights が
/// 乗数を掛けるため避ける）。occasion 未指定と併せて weights == genre 基本重みを保証する。
const int _neutralParticipantCount = 3;

/// 重み補正が掛からない 3 人の参加者。3 名【全員が hasLocation == true】であることが
/// 本テスト群の前提。採点は active = participants.where(hasLocation) の【数】で人数補正を
/// 掛ける（midpoint_service.dart:491 で active 抽出、:656 で active.length を乗数キーに使用）。
///
/// footgun 注意（Cycle 74 Critic W1）: 「位置はスコアに影響しない」は誤り。
/// 軸スコア自体は participant 位置に依存しない（accessScore は distanceMinutes 由来、
/// pDists は表示専用）が、座標を 1 名でも null にすると active.length が 3→2 に落ち、
/// _applySceneParticipantWeights の ==2 乗数（:783-788）が発動して weights が基本重みから
/// 歪み、AC1 の「overall == 内積」前提が【無言で】崩れる。
/// → AC3-1 は list 長ではなく hasLocation 数で凍結し、AC3-4 がこの機構を実証する。
const List<Participant> _participants = [
  Participant(id: '1', name: 'A', lat: 35.658, lng: 139.701),
  Participant(id: '2', name: 'B', lat: 35.660, lng: 139.703),
  Participant(id: '3', name: 'C', lat: 35.662, lng: 139.705),
];

/// 軸スコアが非一様になる「リッチな」店（全フィールド known）。
/// category だけを差し替えて使う。non-uniform でないと AC1 の dot 積が
/// 「どの重みでも同じ」になり判別力を失う（→ AC3 で非一様性を担保）。
Restaurant _richRestaurant(String category) => Restaurant(
      id: 'rich',
      name: 'リッチ店',
      stationIndex: 0,
      category: category,
      rating: 4.0,
      reviewCount: 100,
      priceLabel: '¥4,000',
      priceAvg: 4000,
      tags: const ['個室', '飲み放題'],
      emoji: '🍽',
      description: 'test',
      distanceMinutes: 5, // accessScore を中間値に（0 でも極大でもない）
      address: '東京',
      openHours: '17:00-23:00',
      lat: 35.660,
      lng: 139.702,
      imageUrl: 'https://example.com/a.jpg',
      imageUrls: const [
        'https://example.com/a.jpg',
        'https://example.com/b.jpg',
        'https://example.com/c.jpg',
      ],
      isReservable: true,
      hasPrivateRoom: true,
      nonSmoking: true,
      wifi: true,
      course: true,
      freeDrink: true,
    );

/// category を 1 店だけ採点して ScoredRestaurant を返す。
/// 1 店なので多様性制御（:711 ジャンル/価格上限）は発火しない＝重み効果を分離できる。
ScoredRestaurant _scoreSingle(Restaurant r) {
  final results = MidpointService.scoreRestaurants(
    participants: _participants,
    centroidLat: 35.660,
    centroidLng: 139.702,
    baseRestaurants: [r],
    // occasion / categories / maxBudget は未指定 = 重み補正もハードフィルタも無し
  );
  expect(results, hasLength(1),
      reason: '1 店入力に対し 1 件返るはず（ハードフィルタに掛かっていないか確認）');
  return results.first;
}

/// 露出された 6 軸スコアを契約の軸順 [access, condition, trust, appeal, planFit, usability]
/// で取り出す。
List<double> _axes(ScoredRestaurant s) => [
      s.accessScore,
      s.conditionScore,
      s.trustScore,
      s.appealScore,
      s.planFitScore,
      s.usabilityScore,
    ];

double _dot(List<double> w, List<double> s) {
  var acc = 0.0;
  for (var i = 0; i < 6; i++) {
    acc += w[i] * s[i];
  }
  return acc;
}

void main() {
  group('Cycle 74 [AC1] category→_genreWeights→overall の実行時配線（per-category 厳密）', () {
    // tuned 8 種それぞれで、overall が「凍結重み × 実測軸スコア」の内積に一致することを検証。
    // ハードコード重みへの差し替え・軸インデックス取り違え・case 改名による default 落ちを
    // すべて検知する。
    for (final entry in _frozenGenreWeights.entries) {
      final category = entry.key;
      final weights = entry.value;
      test('[AC1] $category は _genreWeights($category) の重みで合算される', () {
        final sr = _scoreSingle(_richRestaurant(category));
        final expected = _dot(weights, _axes(sr));
        expect(
          sr.score,
          closeTo(expected, 1e-9),
          reason: '$category の overall が「凍結重み × 実測軸スコア」の内積と一致しません。\n'
              '  expected(凍結重みで合算) = $expected\n'
              '  actual(scoreRestaurants) = ${sr.score}\n'
              '  軸スコア実測 [access,condition,trust,appeal,planFit,usability] = ${_axes(sr)}\n'
              '想定原因: (a) scoreRestaurants が _genreWeights(r.category) を使わず固定重みで'
              '合算している / (b) overall の軸インデックス対応がずれた / (c) _genreWeights の'
              "'$category' case が改名され無言で default に落ちた。\n"
              'いずれもランキング品質を静かに劣化させる。意図的な再チューニング時は本テストの'
              '凍結重みも同一 commit で更新すること。',
        );
      });
    }

    test('[AC1] tuned に無いカテゴリは default 重みで合算される', () {
      // 'ラーメン' は _genreWeights の switch に case を持たない → `_ =>`（default）。
      final sr = _scoreSingle(_richRestaurant('ラーメン'));
      final expected = _dot(_frozenDefaultWeights, _axes(sr));
      expect(
        sr.score,
        closeTo(expected, 1e-9),
        reason: 'tuned 外カテゴリ（ラーメン）の overall が default 重みでの内積と一致しません。\n'
            '  expected(default 重み) = $expected\n  actual = ${sr.score}\n'
            'default 重みベクトルが変わった可能性。本テストの _frozenDefaultWeights を確認。',
      );
    });
  });

  group('Cycle 74 [AC2] 重みが実行時に「実際に参照されている」ことの方向性検証', () {
    // バー(appeal 0.28・trust 0.18) と 和食(appeal 0.14・trust 0.26) は
    // _computeAtmosphereFit の base が同じ 0.78（atmosphericCategories）かつ occasion 未指定
    // のため、appealScore を含む全 6 軸スコアが両者で完全一致する。
    // → score の差は【重みベクトルの差だけ】に由来する（重み効果の純粋分離）。
    // appeal が高く trust が低い店では、appeal を重く見る バー が trust を重く見る 和食 を
    // 明確に上回るはず。_genreWeights を無視した固定重みなら両者は同点になり FAIL する。
    test('[AC2] 高 appeal・低 trust の店では バー が 和食 を明確に上回る', () {
      // appeal を上げ（写真3枚）、trust を下げ（評価 null・レビュー0）、
      // planFit/usability を 0 にして軸間コントラストを最大化する。
      Restaurant lowTrustHighAppeal(String category) => Restaurant(
            id: 'la',
            name: '雰囲気店',
            stationIndex: 0,
            category: category,
            rating: null, // trust を下げる
            reviewCount: 0,
            priceLabel: '',
            priceAvg: 0,
            tags: const [],
            emoji: '🍷',
            description: 'test',
            distanceMinutes: 20, // access も下げる
            address: '東京',
            openHours: '18:00-23:00',
            lat: 35.660,
            lng: 139.702,
            imageUrl: 'https://example.com/a.jpg',
            imageUrls: const [
              'https://example.com/a.jpg',
              'https://example.com/b.jpg',
              'https://example.com/c.jpg',
            ],
            isReservable: false,
          );

      final bar = _scoreSingle(lowTrustHighAppeal('バー'));
      final washoku = _scoreSingle(lowTrustHighAppeal('和食'));

      // 同 atmosphere base・occasion 未指定なので 6 軸は一致しているはず（前提の明示）。
      expect(_axes(bar), orderedEquals(_axes(washoku)),
          reason: 'バー と 和食 で軸スコアが一致しない＝前提（同 atmosphere base）が崩れた。'
              'appealScore のカテゴリ依存（_computeAtmosphereFit）が変わった可能性。');

      expect(
        bar.score - washoku.score,
        greaterThan(0.05),
        reason: '高 appeal・低 trust の店で バー(appeal 重視) が 和食(trust 重視) を'
            '明確に上回りませんでした。\n'
            '  バー score   = ${bar.score}\n  和食 score   = ${washoku.score}\n'
            '差が消えるのは scoreRestaurants が category 別重みを実行時に参照していない'
            '（固定重みで合算している）兆候です。',
      );
    });
  });

  group('Cycle 74 [AC3] 偽グリーン防止（前提の健全性チェック）', () {
    test('[AC3-1] 凍結重みベクトルは各々 1.0 に正規化されている', () {
      // sum==1.0 だからこそ「occasion 未指定・3 人」で weights == 基本重み（恒等）になり、
      // AC1 の overall == 内積 が成立する。崩れたら AC1 の前提が無効。
      // 併せて、採点に【実際に使われる】参加者数が補正対象外（==2/>=5 でない）であることを
      // 凍結する。ここで凍結すべきは _participants.length（list 長）ではなく
      // active.length = hasLocation 数（midpoint_service.dart:491 で抽出・:656 で乗数キー）。
      // list 長で凍結すると、座標を 1 名 null 化しても緑のまま（active.length=2 で ==2 乗数が
      // 発動）になり、AC1 の前提崩壊を見逃す偽グリーンになる（Cycle 74 Critic W1）。
      final activeCount = _participants.where((p) => p.hasLocation).length;
      expect(activeCount, _neutralParticipantCount,
          reason: '採点に実際に使われる参加者数（active.length = hasLocation 数）が '
              '_applySceneParticipantWeights の補正対象（==2 / >=5）に入ると '
              'weights != 基本重みになり AC1 の内積一致が崩れる。\n'
              '_participants.length（list 長）ではなく hasLocation 数で凍結すること。'
              '座標 null 化 footgun をここで直接検知する。');
      _frozenGenreWeights.forEach((category, w) {
        final sum = w.reduce((a, b) => a + b);
        expect(sum, closeTo(1.0, 1e-9),
            reason: '$category の凍結重み合計が 1.0 でない（合計=$sum）。'
                '正規化前提が崩れると AC1 の内積一致が成り立たない。');
      });
      final dSum = _frozenDefaultWeights.reduce((a, b) => a + b);
      expect(dSum, closeTo(1.0, 1e-9),
          reason: 'default 重みの合計が 1.0 でない（合計=$dSum）。');
    });

    test('[AC3-2] リッチ fixture の軸スコアは非一様（dot 積が重み差を映す前提）', () {
      // 全軸が同値だと「どの重みベクトルでも内積が同じ」になり AC1 が tautology 化する。
      // 非一様性を担保して AC1 の判別力を裏打ちする。
      final axes = _axes(_scoreSingle(_richRestaurant('居酒屋')));
      final distinct = axes.toSet();
      expect(distinct.length, greaterThan(1),
          reason: 'リッチ fixture の 6 軸スコアが全て同値です（$axes）。'
              'これでは重みベクトルの差が overall に出ず、AC1 が無条件 PASS になります。');
    });

    test('[AC3-3] 凍結重みテーブルは現状の tuned 8 種を過不足なく含む', () {
      // Cycle 73 の AC3（tuned 集合の凍結）と整合。tuned の増減を本 behavioral 側でも気付ける。
      expect(
        _frozenGenreWeights.keys.toSet(),
        equals({'居酒屋', 'カフェ', '焼肉', 'バー', 'フレンチ', 'イタリアン', '和食', '韓国料理'}),
        reason: '凍結重みテーブルのカテゴリ集合が現状の tuned 8 種と一致しません。\n'
            'lib の _genreWeights に case を追加/削除したら、本テーブルと '
            'genre_weight_consistency_guard_cycle73_test の AC3 期待値も同一 commit で更新すること。',
      );
    });

    test('[AC3-4] 採点に使う参加者数は active.length（hasLocation 数）であり座標 null 化で補正が発火する', () {
      // footgun（Cycle 74 Critic W1）の機構を直接実証する behavioral テスト。
      // fixture コメントが過去に主張していた「位置はスコアに影響しない」は誤りで、
      // 座標を 1 名でも null にすると active.length が 3→2 に落ち、
      // _applySceneParticipantWeights の ==2 乗数（midpoint_service.dart:783-788）が発動し、
      // weights が基本重みから歪んで overall（score）が変わる。
      //
      // 軸スコア自体は participant 位置に依存しない（accessScore は distanceMinutes 由来、
      // pDists は表示専用、centroid は引数で固定）。よって score の差は【人数補正＝
      // active.length の変化】だけに由来する＝この footgun の純粋分離になる。
      final neutral = _scoreSingle(_richRestaurant('バー'));

      // 3 人目の座標を落として hasLocation=false にする（active から脱落 → active.length=2）。
      final degraded = MidpointService.scoreRestaurants(
        participants: const [
          Participant(id: '1', name: 'A', lat: 35.658, lng: 139.701),
          Participant(id: '2', name: 'B', lat: 35.660, lng: 139.703),
          Participant(id: '3', name: 'C'), // 座標なし = hasLocation false
        ],
        centroidLat: 35.660,
        centroidLng: 139.702,
        baseRestaurants: [_richRestaurant('バー')],
      );
      expect(degraded, hasLength(1),
          reason: '座標欠落参加者がいても active が 2 名残るため 1 件返るはず。');

      // active 2 名は ==2 乗数の対象。neutral（3 名）と score が異なることで
      // 「位置が active.length を通じて score に影響する」を実証する。
      expect(
        (degraded.first.score - neutral.score).abs(),
        greaterThan(1e-9),
        reason: '座標を 1 名 null 化しても score が変わりませんでした。\n'
            '  neutral(3 名 active) score  = ${neutral.score}\n'
            '  degraded(2 名 active) score = ${degraded.first.score}\n'
            'これは active.length 由来の人数補正（==2 乗数）が weights に効いていない、'
            'もしくは AC3-1 の前提（active.length == 3）が崩れたことを意味する。\n'
            'fixture コメント「位置はスコアに影響しない」は誤りで、位置は active.length を'
            '通じて weights → score に影響する（midpoint_service.dart:491/656/783-788）。',
      );
    });
  });
}
