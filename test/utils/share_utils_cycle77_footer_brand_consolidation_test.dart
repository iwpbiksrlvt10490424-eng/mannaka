// TDD Red フェーズ — Cycle 77:
//   シェアフッターのブランド語「あいまち」を `ShareUtils.footerBrand` に集約
//   ＋ `saved_drafts_screen` のフッター丸ごと複製を単一ソース化
//   ＋ リブランド残骸（旧ブランド「あいまち」）再発の静的ガード新設
//
// 背景（PM が現物確認した defect）:
//   1. `share_utils.dart:25` に `footerBrand = 'あいまち'` 定数があるのに、
//      3 フッター（:93/161/221）はブランド語を **リテラル直書き**
//      （`'あいまち で予約しました'`）しており footerBrand 定数を経由していない。
//      → リブランド時に footerBrand を 1 箇所変えても 3 フッターが取り残される。
//   2. `saved_drafts_screen.dart:186` が `share_utils.dart:161` のフッター文
//      （`'あいまち で集合場所のまんなかから探したお店です'` + App Store URL）を
//      **丸ごと複製**している。同一文の二重管理。
//
//   CLAUDE.md「共通処理は 1 箇所のみ（コピペ禁止）」「リブランド時は全 grep で
//   残骸一掃」を Cycle 24/25 同様に機械ガードで恒久化する。
//
// 出力バイト列は不変（footerBrand == 'あいまち'）。本テストは
//   - 振る舞い（フッター本文バイト列）が不変であること【Green を維持】
//   - フッター文字列が footerBrand 経由の単一ソースになること   【Red→Green】
//   - 旧ブランド「あいまち」が二度と混入しないこと              【Green を維持/恒久ガード】
// の 3 観点を担保する。
//
// ─────────────────────────────────────────────────────────────
// feature-implementer への要求（これらを満たすと Red が Green になる）:
//
//   lib/utils/share_utils.dart:
//     - フッター文脈文字列をすべて footerBrand 補間に置き換える:
//         _writeFooter(sb, '$footerBrand で予約しました');
//         _writeFooter(sb, '$footerBrand で全員の最寄り駅から計算した集合場所です');
//     - selections フッターは saved_drafts と共有するため公開定数に抽出:
//         static const selectionsFooterContext =
//             '$footerBrand で集合場所のまんなかから探したお店です';
//       …として buildLineTextForSelections から
//         _writeFooter(sb, selectionsFooterContext);
//       と呼ぶ。
//
//   lib/screens/saved_drafts_screen.dart:
//     - 丸ごと複製していた 3 行（writeln('')/writeln('あいまち で…')/write(appStoreUrl)）
//       を ShareUtils 経由の単一呼び出しに置き換え、
//       `ShareUtils.selectionsFooterContext` を参照する（リテラル直書きを消す）。
//       出力バイト列は不変に保つこと（先頭の空行 + 文脈文 + App Store URL）。
// ─────────────────────────────────────────────────────────────

import 'dart:io';

import 'package:flutter/material.dart' show TimeOfDay;
import 'package:flutter_test/flutter_test.dart';
import 'package:mannaka/models/meeting_point.dart';
import 'package:mannaka/models/restaurant.dart';
import 'package:mannaka/models/scored_restaurant.dart';
import 'package:mannaka/providers/search_provider.dart';
import 'package:mannaka/utils/share_utils.dart';

const _brand = 'あいまち';
const _oldBrand = 'まちあい';

const _reservationFooter = 'あいまち で予約しました';
const _selectionsFooter = 'あいまち で集合場所のまんなかから探したお店です';
const _meetingPointsFooter = 'あいまち で全員の最寄り駅から計算した集合場所です';

const _shareUtilsPath = 'lib/utils/share_utils.dart';
const _savedDraftsPath = 'lib/screens/saved_drafts_screen.dart';

/// 行頭が `//`（`///` 含む）のコメント行を除いたソースを返す。
/// URL の `//`（`https://`）を壊さないよう、行内コメント剥がしは行わず
/// 「丸ごとコメント行」だけを落とす。
String _codeOnly(String path) {
  return File(path)
      .readAsStringSync()
      .split('\n')
      .where((l) => !l.trimLeft().startsWith('//'))
      .join('\n');
}

/// lib/ 配下の全 .dart ファイルでサブストリングを含むファイル数を数える。
int _libFileOccurrenceCount(String needle) {
  final dir = Directory('lib');
  var count = 0;
  for (final entity in dir.listSync(recursive: true)) {
    if (entity is File && entity.path.endsWith('.dart')) {
      if (_codeOnly(entity.path).contains(needle)) count++;
    }
  }
  return count;
}

Restaurant _restaurant() => Restaurant(
      id: 'r1',
      name: 'テスト食堂',
      stationIndex: 0,
      category: 'イタリアン',
      rating: 4.0,
      reviewCount: 50,
      priceLabel: '¥¥',
      priceAvg: 3000,
      tags: const [],
      emoji: '🍽️',
      description: 'テスト用',
      distanceMinutes: 5,
      address: '渋谷区1-1',
      openHours: '11:00-23:00',
    );

ScoredRestaurant _scored() => ScoredRestaurant(
      restaurant: _restaurant(),
      score: 0.8,
      distanceKm: 0.4,
      participantDistances: const {},
      fairnessScore: 0.8,
    );

MeetingPoint _meetingPoint() => MeetingPoint(
      stationIndex: 0,
      stationName: '新宿',
      stationEmoji: '🚉',
      lat: 35.69,
      lng: 139.70,
      totalMinutes: 20,
      maxMinutes: 12,
      minMinutes: 8,
      averageMinutes: 10,
      fairnessScore: 0.9,
      overallScore: 0.9,
      participantTimes: const {'あや': 12, 'ゆう': 8},
    );

void main() {
  // ── Group A: footerBrand 定数の宣言（既存契約の安全網 / Green を維持） ──
  group('Cycle 77 [A] footerBrand 定数', () {
    test('A1: static const footerBrand が宣言され値は "あいまち"', () {
      final src = _codeOnly(_shareUtilsPath);
      final m = RegExp(
        r"""static\s+const\s+footerBrand\s*=\s*['"]([^'"]+)['"]\s*;""",
      ).firstMatch(src);
      expect(m, isNotNull, reason: '$_shareUtilsPath に footerBrand 定数が必要。');
      expect(m!.group(1), equals(_brand));
    });
  });

  // ── Group B: share_utils の 3 フッターを footerBrand 経由に集約（Red） ──
  group('Cycle 77 [B] share_utils フッターの footerBrand 集約', () {
    test('B1: コード中にブランド語直書きのフッター（"あいまち で…"）が残らない', () {
      final src = _codeOnly(_shareUtilsPath);
      final matches = RegExp("['\"]あいまち\\s*で").allMatches(src).length;
      expect(
        matches,
        equals(0),
        reason: '3 フッターは footerBrand を経由していない（リテラル直書き）。'
            "'\$footerBrand で…' に置き換える。現在 $matches 箇所がリテラル直書き。",
      );
    });

    test('B2: 予約フッターは "\$footerBrand で予約しました" 補間で生成される', () {
      final src = _codeOnly(_shareUtilsPath);
      expect(
        src.contains(r'$footerBrand で予約しました'),
        isTrue,
        reason: 'buildReservationLineText のフッターを footerBrand 補間にする。',
      );
    });

    test('B3: 集合場所フッターは "\$footerBrand で全員の…" 補間で生成される', () {
      final src = _codeOnly(_shareUtilsPath);
      expect(
        src.contains(r'$footerBrand で全員の最寄り駅から計算した集合場所です'),
        isTrue,
        reason: 'buildLineTextForMeetingPoints のフッターを footerBrand 補間にする。',
      );
    });

    test('B4: selections フッターは公開定数 selectionsFooterContext に footerBrand 補間で抽出される',
        () {
      final src = _codeOnly(_shareUtilsPath);
      // saved_drafts と共有するため公開定数化する。値は footerBrand 補間。
      expect(
        RegExp(
          r"""selectionsFooterContext\s*=\s*['"]\$footerBrand で集合場所のまんなかから探したお店です['"]""",
        ).hasMatch(src),
        isTrue,
        reason: 'selectionsFooterContext を footerBrand 補間で公開定数化する。',
      );
    });
  });

  // ── Group C: フッター本文バイト列の不変性（Green を維持＝リファクタの安全網） ──
  group('Cycle 77 [C] フッター本文バイト列は不変', () {
    test('C1: buildReservationLineText の末尾フッターが不変', () {
      final text = ShareUtils.buildReservationLineText(
        restaurantName: 'テスト食堂',
        category: 'イタリアン',
        stationName: '新宿',
        walkMinutes: 5,
        lat: 35.69,
        lng: 139.70,
        meetingDate: DateTime(2026, 6, 19),
        meetingTime: const TimeOfDay(hour: 19, minute: 30),
        groupNames: const ['あや', 'ゆう'],
      );
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue);
      expect(
        text.contains('\n$_reservationFooter\n${ShareUtils.appStoreUrl}'),
        isTrue,
        reason: 'リファクタ後も予約フッターのバイト列は不変。',
      );
    });

    test('C2: buildLineTextForSelections の末尾フッターが不変', () {
      final text = ShareUtils.buildLineTextForSelections(
        SearchState(centroidLat: 35.658, centroidLng: 139.701),
        [(station: '新宿', scored: _scored())],
      );
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue);
      expect(
        text.contains('\n$_selectionsFooter\n${ShareUtils.appStoreUrl}'),
        isTrue,
        reason: 'リファクタ後も selections フッターのバイト列は不変。',
      );
    });

    test('C3: buildLineTextForMeetingPoints の末尾フッターが不変', () {
      final text = ShareUtils.buildLineTextForMeetingPoints(
        SearchState(results: [_meetingPoint()]),
      );
      expect(text.endsWith(ShareUtils.appStoreUrl), isTrue);
      expect(
        text.contains('\n$_meetingPointsFooter\n${ShareUtils.appStoreUrl}'),
        isTrue,
        reason: 'リファクタ後も集合場所フッターのバイト列は不変。',
      );
    });
  });

  // ── Group D: saved_drafts のフッター複製を単一ソース化（Red） ──
  group('Cycle 77 [D] saved_drafts フッター複製の解消', () {
    test('D1: 集合場所フッター文は lib/ 全域でちょうど 1 ファイルにのみ存在する', () {
      // 現在は share_utils.dart と saved_drafts_screen.dart の 2 ファイルに
      // 同一文がコピペされている（二重管理）。share_utils 1 箇所に集約する。
      final count =
          _libFileOccurrenceCount('で集合場所のまんなかから探したお店です');
      expect(
        count,
        equals(1),
        reason: 'フッター文は単一ソース（share_utils.dart）にのみ存在すべき。'
            '現在 $count ファイルに重複。',
      );
    });

    test('D2: saved_drafts_screen はフッター文をリテラル直書きしない', () {
      final src = _codeOnly(_savedDraftsPath);
      expect(
        src.contains('で集合場所のまんなかから探したお店です'),
        isFalse,
        reason: 'saved_drafts はフッターを丸ごと複製している。ShareUtils 経由にする。',
      );
    });

    test('D3: saved_drafts_screen は ShareUtils.selectionsFooterContext を参照する', () {
      final src = _codeOnly(_savedDraftsPath);
      expect(
        src.contains('ShareUtils.selectionsFooterContext'),
        isTrue,
        reason: 'フッター文は ShareUtils の単一ソースを参照して再利用する。',
      );
    });
  });

  // ── Group E: 旧ブランド「まちあい」再発の静的ガード（恒久・Green を維持） ──
  group('Cycle 77 [E] 旧ブランド残骸ガード', () {
    test('E1: share_utils / saved_drafts のコードに旧ブランド "まちあい" が残らない', () {
      for (final path in [_shareUtilsPath, _savedDraftsPath]) {
        expect(
          _codeOnly(path).contains(_oldBrand),
          isFalse,
          reason: '$path に旧ブランド "$_oldBrand" の残骸がある。"$_brand" に統一する。',
        );
      }
    });

    test('E2: lib/ 全域のコードに旧ブランド "まちあい" が残らない', () {
      final count = _libFileOccurrenceCount(_oldBrand);
      expect(
        count,
        equals(0),
        reason: 'リブランド残骸 "$_oldBrand" が $count ファイルに残存。全域で "$_brand" に統一する。',
      );
    });
  });
}
