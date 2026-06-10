// TDD Red フェーズ（Cycle 60: 共有経路の予約 URL ガード横展開）
//
// 背景:
//   予約 URL ガード `isReservationUrlAllowed`（lib/utils/reservation_url.dart）
//   は起動経路（reserved_screen / restaurant_detail_screen）とサーバ側
//   （Cycle 58/59）には全適用済み。しかし **共有経路だけガード漏れ**:
//   `ShareUtils.shortStoreUrl` は生 `hotpepperUrl` を「非空ならそのまま返す」
//   だけで、host/scheme を一切検証せず LINE 共有本文に埋め込んでいる。
//   → 不正 URL（フィッシング / http 平文 / javascript: / 偽装ホスト）を
//     ユーザーが手ずから友人へ拡散しうる。起動経路より伝播リスクが高い。
//
// 受け入れ条件（Engineer への実装依頼）:
//   (1) `ShareUtils.shortStoreUrl` は `hotpepperUrl` が
//       `isReservationUrlAllowed` を満たすときのみそのまま返す。
//       満たさない（許可外 host / http / javascript: / 偽装）ときは
//       hotpepperUrl を無視して maps フォールバックに落とす。
//   (2) 許可 URL（https の hotpepper.jp / *.hotpepper.jp）は従来どおり
//       そのまま返す（既存の正規フローを壊さない）。
//   (3) 共有本文 `buildLineTextForSelections` に許可外 URL を渡しても、
//       本文に当該 URL は一切出ず maps フォールバックに置換される。
//
// スコープ: `lib/utils/share_utils.dart` のみ（reservation_url.dart 本体・
//   functions/・firestore.rules は非接触）。`isReservationUrlAllowed` は
//   呼ぶだけでシグネチャ・挙動を変えない。

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/models/restaurant.dart';
import 'package:mannaka/models/scored_restaurant.dart';
import 'package:mannaka/providers/search_provider.dart';
import 'package:mannaka/utils/share_utils.dart';

// ── ヘルパー（cycle29 と同型） ────────────────────────────
Restaurant _restaurant({
  required String name,
  String? hotpepperUrl,
  String stationName = '',
}) {
  return Restaurant(
    id: 'r1',
    name: name,
    stationIndex: 0,
    category: 'イタリアン',
    rating: 0,
    reviewCount: 50,
    priceLabel: '¥¥',
    priceAvg: 0,
    tags: const [],
    emoji: '🍽️',
    description: 'テスト用',
    distanceMinutes: 5,
    address: '渋谷区1-1',
    openHours: '11:00-23:00',
    hotpepperUrl: hotpepperUrl,
    stationName: stationName,
  );
}

ScoredRestaurant _scored(Restaurant r) => ScoredRestaurant(
      restaurant: r,
      score: 0.8,
      distanceKm: 0.4,
      participantDistances: const {},
      fairnessScore: 0.8,
    );

({String station, ScoredRestaurant scored}) _entry(ScoredRestaurant s) =>
    (station: '渋谷', scored: s);

void main() {
  // ══════════════════════════════════════════════════════════════
  // shortStoreUrl — 許可外 URL はそのまま返さず maps へフォールバック
  // ══════════════════════════════════════════════════════════════
  group('ShareUtils.shortStoreUrl — 予約 URL ガード（許可外は拒否）', () {
    test('hotpepperUrl が無関係ホスト（phishing）のとき maps フォールバックに落とす', () {
      // Red: 現状は非空なのでそのまま phishing URL を返す（CRITICAL 伝播）
      final url = ShareUtils.shortStoreUrl(
        'https://phishing.example/reserve',
        'ガスト',
        '目黒',
      );
      expect(url, isNot(contains('phishing.example')),
          reason: '無関係ホストは共有本文に埋めてはならない（フィッシング拡散）');
      expect(url, startsWith('https://maps.google.com/'),
          reason: '許可外 URL は maps 検索フォールバックに落とすべき');
    });

    test('hotpepperUrl が http:// 平文のとき maps フォールバックに落とす', () {
      // Red: 旧契約「http でもそのまま返す」を Cycle 60 で破棄する。
      // 起動経路は http を拒否済み（reserve_url_security_test）。共有も揃える。
      final url = ShareUtils.shortStoreUrl(
        'http://www.hotpepper.jp/strJ000111222/',
        'ガスト',
        '目黒',
      );
      expect(url, isNot(startsWith('http://')),
          reason: 'http 平文 URL は共有本文に流すべきでない');
      expect(url, startsWith('https://maps.google.com/'),
          reason: 'scheme 不許可のため maps フォールバックに落とすべき');
    });

    test('hotpepperUrl が javascript: スキームのとき maps フォールバックに落とす', () {
      final url = ShareUtils.shortStoreUrl(
        'javascript:alert(1)',
        'ガスト',
        '目黒',
      );
      expect(url, isNot(contains('javascript:')),
          reason: '不正スキームは共有本文に埋めてはならない');
      expect(url, startsWith('https://maps.google.com/'));
    });

    test('hotpepperUrl が許可外ホスト（gnavi）のとき maps フォールバックに落とす', () {
      final url = ShareUtils.shortStoreUrl(
        'https://r.gnavi.co.jp/abc/',
        'ガスト',
        '目黒',
      );
      expect(url, isNot(contains('gnavi')),
          reason: '許可リスト外ホストは拒否する');
      expect(url, startsWith('https://maps.google.com/'));
    });

    test('hotpepperUrl がサフィックス偽装 hotpepper.jp.evil.com のとき maps に落とす', () {
      final url = ShareUtils.shortStoreUrl(
        'https://hotpepper.jp.evil.com/reserve',
        'ガスト',
        '目黒',
      );
      expect(url, isNot(contains('evil.com')),
          reason: 'host が .hotpepper.jp で終わらない偽装は拒否する（境界）');
      expect(url, startsWith('https://maps.google.com/'));
    });
  });

  // ══════════════════════════════════════════════════════════════
  // shortStoreUrl — 許可 URL は従来どおりそのまま返す（正規フロー維持）
  // ══════════════════════════════════════════════════════════════
  group('ShareUtils.shortStoreUrl — 許可 URL はそのまま返す（回帰防止）', () {
    test('https の www.hotpepper.jp のとき そのまま返す', () {
      final url = ShareUtils.shortStoreUrl(
        'https://www.hotpepper.jp/strJ001234567/',
        'ラーメン二郎',
        '新宿',
      );
      expect(url, 'https://www.hotpepper.jp/strJ001234567/',
          reason: '正規の予約 URL（Hotpepper urls.pc）は従来どおり共有する');
    });

    test('https の apex hotpepper.jp のとき そのまま返す', () {
      final url = ShareUtils.shortStoreUrl(
        'https://hotpepper.jp/strJ001/',
        'ラーメン二郎',
        '新宿',
      );
      expect(url, 'https://hotpepper.jp/strJ001/',
          reason: 'apex も同一登録ドメインのため許可する');
    });
  });

  // ══════════════════════════════════════════════════════════════
  // buildLineTextForSelections — 共有本文に許可外 URL を漏らさない
  // ══════════════════════════════════════════════════════════════
  group('ShareUtils.buildLineTextForSelections — 本文への許可外 URL 漏れ防止', () {
    test('許可外 hotpepperUrl の店を共有しても本文に当該 URL が出ず maps に置換される', () {
      final r = _restaurant(
        name: 'テスト食堂',
        hotpepperUrl: 'https://phishing.example/reserve',
        stationName: '渋谷',
      );
      final text = ShareUtils.buildLineTextForSelections(
        SearchState(),
        [_entry(_scored(r))],
      );

      expect(text.contains('phishing.example'), isFalse,
          reason: 'LINE 共有本文にフィッシング URL を載せてはならない');
      expect(text.contains('maps.google.com/?q='), isTrue,
          reason: '許可外 URL は maps 検索フォールバックに置換されるべき');
    });

    test('許可 hotpepperUrl の店は本文に当該 URL がそのまま入る（回帰防止）', () {
      const url = 'https://www.hotpepper.jp/strJ001234567/';
      final r = _restaurant(
        name: 'テスト食堂',
        hotpepperUrl: url,
        stationName: '渋谷',
      );
      final text = ShareUtils.buildLineTextForSelections(
        SearchState(),
        [_entry(_scored(r))],
      );

      expect(text.contains('  $url\n'), isTrue,
          reason: '正規 URL は従来どおり本文に入る');
      expect(text.contains('maps.google.com/?q='), isFalse,
          reason: '許可 URL のときフォールバックに落ちてはならない');
    });
  });

  // ══════════════════════════════════════════════════════════════
  // 回帰: 日時ブロック付き共有でも許可判定だけが効き、他フォーマットは不変
  // ══════════════════════════════════════════════════════════════
  group('ShareUtils.buildLineTextForSelections — フォーマット非破壊の確認', () {
    test('許可外 URL でも 見出し・番号・末尾フッターのフォーマットは保たれる', () {
      final r = _restaurant(
        name: 'テスト食堂',
        hotpepperUrl: 'https://phishing.example/x',
        stationName: '渋谷',
      );
      final text = ShareUtils.buildLineTextForSelections(
        SearchState(selectedMeetingTime: const TimeOfDay(hour: 19, minute: 30)),
        [_entry(_scored(r))],
      );

      expect(text, startsWith('お店の候補です\n'),
          reason: 'ガード追加で見出しが壊れてはならない');
      expect(text.contains('\n🗓 19:30\n'), isTrue,
          reason: '日時ブロックは不変');
      expect(text.contains('1. テスト食堂（渋谷駅）\n'), isTrue,
          reason: '番号付き店舗行は不変');
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue,
          reason: '末尾フッター（appStoreUrl 終端）は不変');
    });
  });
}
