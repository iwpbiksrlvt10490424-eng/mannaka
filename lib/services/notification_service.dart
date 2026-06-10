import 'package:shared_preferences/shared_preferences.dart';

class NotificationService {
  static const _lastSearchKey = 'last_search_timestamp';
  static const _searchCountKey = 'search_count_total';
  static const _reviewPromptShownKey = 'review_prompt_shown_v1';

  /// レビュー誘導を出す閾値。
  /// 一定回数使ってから出すことで「気に入ったユーザーだけ」に届く設計。
  /// 5 回 = 集合場所決めを 5 回成功させた = 価値を実感した と判断。
  static const reviewPromptThreshold = 5;

  static Future<void> recordSearch() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        _lastSearchKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// 探す ボタン押下時に呼ぶ。検索回数を +1 し、
  /// 閾値到達かつ未表示なら true（→ UI 側でレビュー誘導ダイアログを出す）。
  /// 一度 true を返したら以降は false を返す（"あとで" でも再勧誘しない）。
  static Future<bool> markSearchAndShouldPromptReview() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
        _lastSearchKey, DateTime.now().millisecondsSinceEpoch);
    final shown = prefs.getBool(_reviewPromptShownKey) ?? false;
    final count = (prefs.getInt(_searchCountKey) ?? 0) + 1;
    await prefs.setInt(_searchCountKey, count);
    if (shown) return false;
    if (count < reviewPromptThreshold) return false;
    await prefs.setBool(_reviewPromptShownKey, true);
    return true;
  }

  static Future<bool> shouldShowRetentionNudge() async {
    final prefs = await SharedPreferences.getInstance();
    final last = prefs.getInt(_lastSearchKey);
    if (last == null) return false;
    final daysSince = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(last))
        .inDays;
    return daysSince >= 3; // 3日以上使っていない場合
  }
}
