import 'package:flutter/material.dart' show TimeOfDay;
import 'package:url_launcher/url_launcher.dart';
import '../models/scored_restaurant.dart';
import '../providers/search_provider.dart';
import 'reservation_url.dart';

/// LINE 共有まわりの純関数 + 起動ヘルパー集。
///
/// 文面方針（v1.0.9）:
/// - 押し売りキャッチコピーは置かない（受信側の不快感が一番の DL ブロッカー）
/// - データそのものを主役にする。装飾語は最小限
/// - 末尾フッターは「あいまち」 + App Store URL の 2 行だけで統一
class ShareUtils {
  static const appStoreId = '6761008332';
  static const appStoreUrl =
      'https://apps.apple.com/jp/app/aimachi/id$appStoreId';

  /// レビュー直接書き込みダイアログを開く iOS ネイティブ URL。
  static const appStoreReviewUrl =
      'itms-apps://itunes.apple.com/app/id$appStoreId?action=write-review';

  /// LINE 共有本文の末尾フッター（ブランド名のみ）。
  /// 旧 `lineDownloadCta` の「あなたもあいまち（無料）で…」は宣伝感が強く
  /// 受信側の反応を下げていたため撤去。URL と並べたブランド名 1 行のみ。
  static const footerBrand = 'あいまち';

  /// 旧フィールド互換（既存テストで参照）。新コードでは footerBrand を使う。
  static const lineDownloadCta = footerBrand;

  /// 選択候補シェアの末尾フッター文（文脈説明）。
  /// saved_drafts_screen と共有する単一ソース（コピペ禁止）。
  static const selectionsFooterContext =
      '$footerBrand で集合場所のまんなかから探したお店です';

  /// 末尾フッター（1 行の文脈説明 + App Store URL）を StringBuffer に追加。
  /// `sb.write(appStoreUrl)` で終わるため最後は改行しない（LINE の URL
  /// プレビュー表示の都合）。
  ///
  /// [context] にコンテキスト固有の説明文（例: "あいまち で予約しました"）を
  /// 渡すと、その 1 行がブランド名の代わりに入る。デフォルトはブランド名のみ。
  /// このフックで「あいまち が何をしたか」を受信側に短く伝え、自然に
  /// アプリ存在を認知させる（押し売り CTA は使わない）。
  static void _writeFooter(StringBuffer sb, [String? context]) {
    sb.writeln('');
    sb.writeln(context ?? footerBrand);
    sb.write(appStoreUrl);
  }

  /// Hotpepper 予約後の LINE 本文。
  /// 店舗情報・日時・メンバー・地図 URL を順に並べる。data が無い項目は省略。
  static String buildReservationLineText({
    required String restaurantName,
    required String category,
    required String stationName,
    required int? walkMinutes,
    required double? lat,
    required double? lng,
    required DateTime? meetingDate,
    required TimeOfDay? meetingTime,
    required List<String> groupNames,
  }) {
    final sb = StringBuffer();
    sb.writeln('お店を予約しました');
    sb.writeln('');
    sb.writeln('📍 $restaurantName');
    if (category.isNotEmpty) sb.writeln(category);

    final walkInfo = <String>[
      if (stationName.isNotEmpty) '$stationName駅',
      if (walkMinutes != null && walkMinutes > 0) '徒歩$walkMinutes分',
    ].join('から');
    if (walkInfo.isNotEmpty) sb.writeln(walkInfo);

    if (meetingDate != null || meetingTime != null) {
      final parts = <String>[];
      if (meetingDate != null) {
        parts.add('${meetingDate.month}/${meetingDate.day}');
      }
      if (meetingTime != null) {
        final h = meetingTime.hour.toString().padLeft(2, '0');
        final m = meetingTime.minute.toString().padLeft(2, '0');
        parts.add('$h:$m');
      }
      sb.writeln('');
      sb.writeln('🗓 ${parts.join(' ')}');
    }

    final cleanGroup = groupNames.where((n) => n.isNotEmpty).toList();
    if (cleanGroup.isNotEmpty) {
      sb.writeln('👥 ${cleanGroup.join('、')}');
    }

    if (lat != null && lng != null) {
      sb.writeln('');
      sb.writeln('https://maps.google.com/maps?q=$lat,$lng');
    }

    _writeFooter(sb, '$footerBrand で予約しました');
    return sb.toString();
  }

  /// LINE 本文に入れる「お店ページへのリンク」を短く返す。
  /// 優先順: Hotpepper URL → lat/lng クエリ → テキスト検索（最終手段）。
  static String shortStoreUrl(
    String? hotpepperUrl,
    String name,
    String stationName, {
    double? lat,
    double? lng,
  }) {
    // 予約 URL ガードを共有経路にも横展開（Cycle 60）。
    // 許可（https の hotpepper.jp 系）のときだけそのまま共有し、
    // 許可外（http 平文 / 別ホスト / 偽装 / 空・空白）は maps へ落とす。
    if (hotpepperUrl != null && isReservationUrlAllowed(hotpepperUrl)) {
      return hotpepperUrl;
    }
    if (lat != null && lng != null) {
      return 'https://maps.google.com/?q=$lat,$lng';
    }
    final bits = <String>[
      if (name.isNotEmpty) name,
      if (stationName.isNotEmpty) stationName,
    ];
    return 'https://maps.google.com/?q=${Uri.encodeComponent(bits.join(' '))}';
  }

  /// 選択されたお店候補（最大 5 件）を LINE で共有する本文。
  /// 選択 UI 側で 6 件目以降のタップは SnackBar でブロックする。
  /// 本文側でも `.take(5)` で保険。
  static String buildLineTextForSelections(
    SearchState state,
    List<({String station, ScoredRestaurant scored})> selections,
  ) {
    if (selections.isEmpty) return '';

    final top = selections.take(5).toList();

    final sb = StringBuffer();
    sb.writeln('お店の候補です');
    sb.writeln('');

    final date = state.selectedDate;
    final time = state.selectedMeetingTime;
    if (date != null || time != null) {
      final parts = <String>[];
      if (date != null) parts.add('${date.month}/${date.day}');
      if (time != null) {
        parts.add(
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
      }
      sb.writeln('🗓 ${parts.join(' ')}');
    }

    for (var i = 0; i < top.length; i++) {
      final station = top[i].station;
      final r = top[i].scored.restaurant;
      sb.writeln('');
      sb.writeln('${i + 1}. ${r.name}（$station駅）');
      // v1.0.9+4: ★評価は UI/共有テキスト全廃。
      final meta = <String>[r.category, r.priceStr];
      sb.writeln('  ${meta.join(' / ')}');
      sb.writeln(
          '  ${shortStoreUrl(r.hotpepperUrl, r.name, r.stationName, lat: r.lat, lng: r.lng)}');
    }

    _writeFooter(sb, selectionsFooterContext);
    return sb.toString();
  }

  /// LINE アプリ起動の共通ヘルパ。
  /// iOS で https の LINE 共有 URL は Safari 経由で常に canLaunch=true を
  /// 返してしまうため、line スキーム（line://msg/text/?...）で未インストール
  /// 検知を確実に効かせる。
  static Future<bool> launchLineWithText(String text) async {
    if (text.isEmpty) return false;
    final encoded = Uri.encodeComponent(text);
    final lineUrl = Uri.parse('line://msg/text/?$encoded');
    if (!await canLaunchUrl(lineUrl)) return false;
    await launchUrl(lineUrl, mode: LaunchMode.externalApplication);
    return true;
  }

  /// 選択順の候補リストを LINE で共有する（本文の実処理）。
  static Future<bool> shareSelectionsToLine(
    SearchState state,
    List<({String station, ScoredRestaurant scored})> selections,
  ) async {
    return launchLineWithText(buildLineTextForSelections(state, selections));
  }

  /// 集合駅候補（MeetingPoint 一覧）を LINE で共有する本文。
  /// 駅ごとに 📍 駅名 → ⏱ 参加者の移動時間 → 地図 URL の 3 行。
  static String buildLineTextForMeetingPoints(SearchState state) {
    if (state.results.isEmpty) return '';

    final sb = StringBuffer();
    sb.writeln('集合場所の候補です');
    sb.writeln('');

    final date = state.selectedDate;
    final time = state.selectedMeetingTime;
    if (date != null || time != null) {
      final parts = <String>[];
      if (date != null) parts.add('${date.month}/${date.day}');
      if (time != null) {
        parts.add(
            '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}');
      }
      sb.writeln('🗓 ${parts.join(' ')}');
      sb.writeln('');
    }

    for (var i = 0; i < state.results.length && i < 5; i++) {
      final point = state.results[i];
      if (i > 0) sb.writeln('');
      sb.writeln('📍 ${point.stationName}駅');
      if (point.participantTimes.isNotEmpty) {
        final line = point.participantTimes.entries
            .map((e) => '${e.key} ${e.value}分')
            .join(' / ');
        sb.writeln('⏱ $line');
      }
      sb.writeln('https://maps.google.com/?q=${point.lat},${point.lng}');
    }

    _writeFooter(sb, '$footerBrand で全員の最寄り駅から計算した集合場所です');
    return sb.toString();
  }

  /// 集合駅候補の LINE 共有を起動。
  static Future<bool> shareMeetingPointsToLine(SearchState state) async {
    return launchLineWithText(buildLineTextForMeetingPoints(state));
  }

  /// 友達を あいまち に招待する LINE 本文。
  /// マイページの「LINEで紹介する」から呼ぶ。会話っぽい短文。
  static String buildInviteFriendsText({String? hostName}) {
    final from = (hostName != null && hostName.trim().isNotEmpty)
        ? hostName.trim()
        : null;
    final sb = StringBuffer();
    sb.writeln('集合場所、これで決まるよ');
    sb.writeln('全員の最寄り駅を入れるだけ');
    if (from != null) {
      sb.writeln('');
      sb.writeln('— $from より');
    }
    _writeFooter(sb);
    return sb.toString();
  }

  /// 友達を あいまち に招待する LINE を起動。
  static Future<bool> inviteFriendsViaLine({String? hostName}) async {
    return launchLineWithText(buildInviteFriendsText(hostName: hostName));
  }
}
