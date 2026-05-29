import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _howToSteps = [
    (
      Icons.group_add_rounded,
      'メンバーを追加する',
      '「探す」画面で参加者の名前と出発駅を入力します。自分の出発駅はホームに設定しておくと毎回自動入力されます。',
    ),
    (
      Icons.tune_rounded,
      '好みを設定する',
      '価格帯・ジャンル・人数などの条件を選んでください。条件は後からでも変更できます。',
    ),
    (
      Icons.search_rounded,
      'お店を探す',
      '「このメンバーで探す」を押すと、全員の出発駅を考慮してちょうど良いエリアのお店を自動で提案します。',
    ),
    (
      Icons.restaurant_menu_rounded,
      'お店を決める',
      'お店一覧から気になるお店を選んで詳細を確認。予約ページへのリンクからHotpepperで予約できます。',
    ),
    (
      Icons.share_rounded,
      'LINEでシェアする',
      '予約が完了したら「LINEでシェア」でお店・住所・最寄り駅をまとめてグループに送れます。',
    ),
    (
      Icons.check_circle_outline_rounded,
      '行ったお店に記録する',
      '「予定」画面の「決定！行った」ボタンを押すと行ったお店に記録されます。誰と行ったかグループ名も残ります。',
    ),
  ];

  static const _faqs = [
    (
      '最適なお店はどうやって決まるの？',
      '全員の出発駅からの移動時間を計算して、誰かが極端に遠くならないよう「公平さ」を重視して自動でおすすめします。予約しやすいお店ほど上位に表示されます。',
    ),
    (
      '自分の出発駅を毎回入力したくない',
      'マイページでホーム駅を登録しておくと、「探す」画面を開いたときに自動で入力されます。現在地を設定すると最寄駅が自動入力できます。',
    ),
    (
      'ホーム画面で現在地周辺のお店が表示されない',
      '位置情報サービスが OFF になっていると表示されません。ホーム画面の「位置情報を ON にしてください」というカードをタップすると設定画面が開きます。ONにすると現在地から半径800m以内のお店が地図上のピンとリストの両方で表示されます。',
    ),
    (
      'ホーム画面のピンをタップしたら何ができる？',
      'ピンをタップするとお店の名前・カテゴリ・★評価が画面上部にプレビュー表示されます。さらにタップすると、お店の詳細画面（住所・営業時間・口コミ・予約リンク等）が開きます。',
    ),
    (
      'よく使う駅をすぐ選べるようにしたい',
      '探す画面で駅を選ぶと自動的にお気に入りとして保存され、次回から入力欄の上部に表示されます（最大3件）。',
    ),
    (
      'よく集まるメンバーを保存したい',
      '探す画面で駅を入れた状態で「グループに保存」をタップすると保存されます。次回は「保存グループを使用」から一発で呼び出せます。',
    ),
    (
      '日にちと時間を指定したい',
      '探す画面の日付バーをタップすると、カレンダーと予約時間（ホイールピッカー）を指定できます。指定した時間帯に開いているお店だけが提案されます。',
    ),
    (
      'お店のジャンルで絞り込みたい',
      '結果画面の上部ジャンルチップか、右上「条件を変更」から細かく絞り込めます。予約可のみ・個室・飲み放題・チェーン店除外も可能。',
    ),
    (
      '探す画面の項目が多すぎる',
      '日程・シーン・個室などの細かい指定は「詳細条件」を開いてから入力できます。最初は駅・ジャンル・予算だけで検索できます。',
    ),
    (
      '気になるお店を複数人に相談したい',
      'お店カード右上の「+」で候補に追加すると、下部のバーに「N件をLINEで送る」が表示されます。複数の駅から選んだ候補も駅ごとにまとまって送信されます。',
    ),
    (
      '集合駅をLINEで共有したい',
      '結果画面の上にある集合場所カードの「この場所をLINEで共有」ボタンから、集合駅と参加者の移動時間をまとめてLINEで送れます。',
    ),
    (
      'LINEで送れるお店は何件？',
      '1回で送れるのは5件までです。お店カード右上の「+」で候補に追加すると、下部のバーから選択した順にまとめて LINE に送れます。',
    ),
    (
      'お店のリンクをタップすると何が見られる？',
      'Google の店舗ページが開き、口コミ・写真・メニュー・営業時間などを確認できます。',
    ),
    (
      '今は送れないので候補を保存しておきたい',
      '下部バーの「保存」で下書きとして保存できます。マイページ>保存した候補からあとでまとめて LINE に送れます。',
    ),
    (
      '友達がアプリを持っていなくても使える？',
      'LINE 本文に駅ごとの候補と Google の店舗ページ URL が入るので、相手はアプリなしでも内容を読めます。相手にも Aimachi を使ってもらえば、同じ条件で自分で探せます。',
    ),
    (
      '過去に見たお店をもう一度見たい',
      '「履歴」タブには、過去の検索で詳細を開いた（タップした）お店だけが集合駅ごとに残ります。カードをタップすると、そのとき閲覧したお店の一覧を見返せます。表示しただけでタップしなかったお店は履歴に残りません。',
    ),
    (
      '行ったお店の記録を消したい',
      '「履歴」→「行ったお店」タブでカードを左にスワイプすると1件ずつ削除できます。',
    ),
    (
      '予約したお店はどこで確認できる？',
      '「予定」タブに保存されます。お店に行ったら「決定！行った」を押すと「行ったお店」に記録が移ります。',
    ),
    (
      '行ったお店を手動で追加したい',
      '履歴画面の「行ったお店」タブ右下の「+」から手動追加できます。予定画面も同様です。',
    ),
    (
      '「予約ページへ進む」を押すと何が起きる？',
      '外部の予約サイト（Hotpepper など）が開きます。Aimachi 内では予約は完結しません。予約後に「予定」タブに自動で記録されます。',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('使い方・よくある質問',
            style: TextStyle(fontWeight: FontWeight.w700)),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // ─── 使い方 ────────────────────────────────────────────────────
          _sectionHeader('使い方'),
          const SizedBox(height: 8),
          ...List.generate(_howToSteps.length, (i) {
            final step = _howToSteps[i];
            return _HowToItem(
              step: i + 1,
              icon: step.$1,
              title: step.$2,
              description: step.$3,
            );
          }),

          const SizedBox(height: 28),

          // ─── よくある質問 ──────────────────────────────────────────────
          _sectionHeader('よくある質問'),
          const SizedBox(height: 8),
          ..._faqs.map((faq) => _FaqItem(q: faq.$1, a: faq.$2)),

          const SizedBox(height: 32),
          Center(
            child: Text(
              'バージョン 1.0.8',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade400),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 4),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

// ─── 使い方ステップアイテム ──────────────────────────────────────────────────

class _HowToItem extends StatelessWidget {
  const _HowToItem({
    required this.step,
    required this.icon,
    required this.title,
    required this.description,
  });
  final int step;
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '$step',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, size: 15, color: AppColors.primary),
                    const SizedBox(width: 6),
                    Text(title,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                      height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── FAQアコーディオン ────────────────────────────────────────────────────────

class _FaqItem extends StatefulWidget {
  const _FaqItem({required this.q, required this.a});
  final String q;
  final String a;

  @override
  State<_FaqItem> createState() => _FaqItemState();
}

class _FaqItemState extends State<_FaqItem> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Text('Q',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(widget.q,
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w600)),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: Colors.grey.shade400,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('A',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF10B981))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.a,
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600,
                          height: 1.6),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
