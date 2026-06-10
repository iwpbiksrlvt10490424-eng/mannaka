import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../theme/app_theme.dart';

/// 既存ユーザー向けの「使い方」画面。オンボーディングと同じ内容を
/// いつでも再確認できるようにするための読み物型チュートリアル。
/// 各項目は「何ができるか / どこにあるか」を 1 対で示す。
class TutorialScreen extends ConsumerWidget {
  const TutorialScreen({super.key});

  static const _sections = <_Section>[
    _Section(
      icon: Icons.search_rounded,
      title: '① 駅を入れる',
      body: '自分と友達の最寄り駅を入れるだけ。\n'
          '全員が公平に集まれる駅周辺のお店を提案します。',
      where: '探すタブ',
    ),
    _Section(
      icon: Icons.group_add_rounded,
      title: '② 友達を追加（最大9人）',
      body: '名前と駅を入れるだけ。よく集まる人は\n'
          '「このメンバーを保存」で次回ワンタップ。',
      where: '探すタブ',
    ),
    _Section(
      icon: Icons.tune_rounded,
      title: '③ 詳細条件で絞り込み（任意）',
      body: '日程・予算・シーン・個室など、\n'
          'こだわりがあれば「詳細条件」を開いて選びます。',
      where: '探すタブ',
    ),
    _Section(
      icon: Icons.restaurant_rounded,
      title: '④ 真ん中のお店を探す',
      body: '全員の駅と条件が決まったらタップ。\n'
          '集合駅と店舗候補が一覧で出ます。',
      where: '探すタブ下部のボタン',
    ),
    _Section(
      icon: Icons.chat_rounded,
      title: '⑤ 結果をLINEで共有',
      body: '気になる店を最大5件まで選んでLINEへ。\n'
          '集合駅は別ボタンでまとめて送れます。',
      where: '結果画面の下部バー / 集合場所カード',
    ),
    _Section(
      icon: Icons.bookmark_outline_rounded,
      title: '見たお店だけが履歴に残る',
      body: '詳細を開いたお店だけが履歴に残ります。\n'
          '集合駅ごとに自動で整理されます。',
      where: '履歴タブ',
    ),
    _Section(
      icon: Icons.event_available_rounded,
      title: '予定・行ったお店を記録',
      body: '予約したお店や行ったお店を手動で追加。\n'
          '日付とメモを残せます。',
      where: '予定 / 行ったお店',
    ),
    _Section(
      icon: Icons.open_in_new_rounded,
      title: '予約は外部サイトで',
      body: '「予約ページへ進む」を押すと、Hotpepper など\n'
          '外部の予約サイトが開きます。',
      where: 'お店の詳細画面',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('使い方'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.textPrimary,
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _sections.length,
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _SectionCard(section: _sections[i]),
      ),
    );
  }
}

class _Section {
  const _Section({
    required this.icon,
    required this.title,
    required this.body,
    required this.where,
  });
  final IconData icon;
  final String title;
  final String body;
  final String where;
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.section});
  final _Section section;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: AppColors.cardShadow,
      ),
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(section.icon,
                color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(section.title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    )),
                const SizedBox(height: 4),
                Text(section.body,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.6,
                    )),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 13, color: AppColors.textTertiary),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        section.where,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
