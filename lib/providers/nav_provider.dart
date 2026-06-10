import 'package:flutter_riverpod/flutter_riverpod.dart';

/// アプリ全体のボトムナビゲーションインデックス
/// 設定画面などどこからでも参照・変更できるよう providers/ に配置
final navIndexProvider = StateProvider<int>((ref) => 0);

/// コーチマーク再表示リクエスト用カウンタ。
/// マイページ「使い方をもう一度見る」タップで increment し、
/// 探す画面の ref.listen で検知してコーチマークを起動する。
/// IndexedStack 等で initState が再実行されない構成への回避策。
final coachmarkReplayRequestProvider = StateProvider<int>((ref) => 0);
