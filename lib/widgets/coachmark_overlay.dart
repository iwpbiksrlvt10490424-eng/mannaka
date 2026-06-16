import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// チュートリアル 1 ステップの定義。
/// [targetKey] が null の場合は全画面オーバーレイで説明だけ表示する
/// （例: 結果画面の挙動の予告など、対象 UI が現画面に存在しない場合）。
class CoachmarkStep {
  const CoachmarkStep({
    required this.targetKey,
    required this.title,
    required this.description,
    this.radius = 16,
    this.padding = 6,
  });

  final GlobalKey? targetKey;
  final String title;
  final String description;
  final double radius;
  final double padding;
}

/// 半透明オーバーレイ + ターゲットの周囲だけ"窓抜き"してハイライトし
/// 説明テキストカード + 「次へ」ボタンを表示するコーチマーク。
/// 強調枠 / 説明カードの遷移は滑らかにアニメーションする。
class CoachmarkOverlay {
  CoachmarkOverlay._();

  static Future<void> show(
    BuildContext context, {
    required List<CoachmarkStep> steps,
  }) {
    if (steps.isEmpty) return Future.value();
    return Navigator.of(context, rootNavigator: true).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierDismissible: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (_, __, ___) => _CoachmarkView(steps: steps),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }
}

class _CoachmarkView extends StatefulWidget {
  const _CoachmarkView({required this.steps});
  final List<CoachmarkStep> steps;

  @override
  State<_CoachmarkView> createState() => _CoachmarkViewState();
}

class _CoachmarkViewState extends State<_CoachmarkView> {
  int _index = 0;
  Rect? _currentRect;
  // 説明カードの実測高さ。固定推定だと長文ステップで枠と噛み合わないため実測する。
  // AnimatedSwitcherは切替中に新旧カードを同時保持するためkeyはステップ別にする
  // （単一GlobalKeyだとDuplicate GlobalKeyで落ちる）。
  final Map<int, GlobalKey> _cardKeys = {};
  double _cardHeight = 200;

  GlobalKey _cardKeyFor(int i) => _cardKeys.putIfAbsent(i, () => GlobalKey());

  void _measureCard() {
    final ctx = _cardKeys[_index]?.currentContext;
    final h = (ctx?.findRenderObject() as RenderBox?)?.size.height;
    if (h != null && (h - _cardHeight).abs() > 1) {
      setState(() => _cardHeight = h);
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  Future<void> _measure() async {
    final step = widget.steps[_index];
    if (step.targetKey == null) {
      // ターゲット無しステップ。全画面オーバーレイで説明のみ。
      setState(() => _currentRect = null);
      return;
    }
    final ctx = step.targetKey!.currentContext;
    if (ctx == null) {
      _advance();
      return;
    }

    // v1.0.9+6: ターゲットを画面中央付近まで自動スクロールしてから測定する。
    // ListView 下方の項目（例: 詳細条件 ExpansionTile）が画面外でも、
    // ユーザーが「どこの説明か」が一目で分かるようになる。
    // Scrollable.ensureVisible は最寄りの Scrollable を見つけてアニメ
    // させる。Scrollable 外なら例外を投げるが catch して続行。
    try {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.35, // ビューポート上から 35% の位置に target を置く
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
      );
    } catch (_) {
      // Scrollable 外 or 既に可視範囲内 → スクロール不要、続行
    }
    if (!mounted) return;

    // スクロール完了後、GlobalKey から再取得（async ギャップ後の安全側）。
    // currentContext が non-null = ウィジェットがツリーに残っている保証。
    final ctxAfter = step.targetKey!.currentContext;
    if (ctxAfter == null || !ctxAfter.mounted) {
      _advance();
      return;
    }
    final box = ctxAfter.findRenderObject() as RenderBox?;
    if (box == null || !box.attached) {
      _advance();
      return;
    }
    final pos = box.localToGlobal(Offset.zero);
    final size = box.size;
    setState(() {
      _currentRect = Rect.fromLTWH(
        pos.dx - step.padding,
        pos.dy - step.padding,
        size.width + step.padding * 2,
        size.height + step.padding * 2,
      );
    });
  }

  void _advance() {
    HapticFeedback.lightImpact();
    if (_index >= widget.steps.length - 1) {
      Navigator.of(context).pop();
      return;
    }
    setState(() => _index++);
    WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
  }

  void _skip() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) => _measureCard());
    final mq = MediaQuery.of(context);
    final step = widget.steps[_index];
    final isLast = _index == widget.steps.length - 1;
    final rect = _currentRect;

    // 説明カードの高さは実測値(_cardHeight)を使う（固定推定だと長文でズレる）。
    final estimatedCardHeight = _cardHeight;
    final safeTop = mq.padding.top + 16;
    final safeBottom = mq.padding.bottom + 16;

    // 説明カードを「強調枠の下」「上」「画面下部固定」のどこに置くか判定。
    // v1.0.9+5 修正: 旧仕様は rect.center.dy < height*0.45 だけで判定し、
    // ターゲットが画面外（スクロール下方）にあると card.bottom がマイナスに
    // なって「次へ」ボタンが画面外になっていた。空きスペースを実測する。
    final bool cardBelowTarget;
    if (rect == null) {
      cardBelowTarget = false;
    } else {
      final spaceBelow = mq.size.height - rect.bottom - safeBottom - 14;
      final spaceAbove = rect.top - safeTop - 14;
      // どちらの空間も card より小さければ「下半固定」扱い（rect==null と同等）
      if (spaceBelow >= estimatedCardHeight) {
        cardBelowTarget = true;
      } else if (spaceAbove >= estimatedCardHeight) {
        cardBelowTarget = false;
      } else {
        // どちらにも入らない → ターゲット強調はそのまま、card は安全な
        // 画面下部に固定する（rect != null だが下部固定 = 兼用）。
        cardBelowTarget = false; // 下記で fallback パスへ
      }
    }
    // ターゲットが画面外（スクロールで隠れた領域 or 画面外上）にあるか。
    final bool targetOffscreen = rect != null &&
        (rect.bottom < safeTop || rect.top > mq.size.height - safeBottom);
    // 真に「上下どちらにも収まらない」or ターゲット画面外フラグ。
    final bool cardFloatsAtBottom = targetOffscreen ||
        (rect != null &&
            (mq.size.height - rect.bottom - safeBottom - 14 <
                estimatedCardHeight) &&
            (rect.top - safeTop - 14 < estimatedCardHeight));

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          // 1) 半透明黒 + ターゲット部分を窓抜き。
          //    rect の変化に合わせて TweenAnimationBuilder で滑らかに補間。
          Positioned.fill(
            child: GestureDetector(
              onTap: rect == null ? _advance : null,
              child: TweenAnimationBuilder<Rect?>(
                // TweenAnimationBuilder は end が null だと assert で落ちる。
                // 「ターゲット無し」を Rect.zero（0x0 矩形）でエンコードして
                // _HolePainter 側で isEmpty なら穴なしと解釈する。
                // これで null ⇄ 矩形 の遷移もスムーズに animate される。
                tween: RectTween(end: rect ?? Rect.zero),
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                builder: (context, animatedRect, _) {
                  return CustomPaint(
                    painter: _HolePainter(
                      hole: animatedRect,
                      radius: step.radius,
                      overlayColor: Colors.black.withValues(alpha: 0.62),
                    ),
                    child: const SizedBox.expand(),
                  );
                },
              ),
            ),
          ),
          // 2) 進捗 + スキップ（右上）。
          Positioned(
            top: mq.padding.top + 8,
            right: 8,
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${_index + 1} / ${widget.steps.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _skip,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 36),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('スキップ',
                      style: TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ),
          // 3) 説明カード（タイトル + 本文 + 次へ / OK ボタン）。
          //    AnimatedPositioned は top/bottom の null⇄非null 補間が
          //    崩れて位置がずれるため使わない。Positioned のみで配置し、
          //    フェード切替は AnimatedSwitcher に一本化する。
          //
          //    v1.0.9+5: ターゲットが画面外スクロール領域にある場合や
          //    上下とも余白不足のときは「画面下部固定」にフォールバック。
          //    これで「次へ」ボタンが画面外に消えるバグを根絶。
          Positioned(
            left: 16,
            right: 16,
            top: (rect != null && cardBelowTarget && !cardFloatsAtBottom)
                ? rect.bottom + 14
                : null,
            bottom: (rect == null || cardFloatsAtBottom)
                ? mq.padding.bottom + 28
                : (cardBelowTarget
                    ? null
                    : (mq.size.height - rect.top) + 14),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: child,
              ),
              child: _DescriptionCard(
                key: ValueKey(_index),
                measureKey: _cardKeyFor(_index),
                title: step.title,
                description: step.description,
                isLast: isLast,
                onNext: _advance,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DescriptionCard extends StatelessWidget {
  const _DescriptionCard({
    super.key,
    this.measureKey,
    required this.title,
    required this.description,
    required this.isLast,
    required this.onNext,
  });
  final GlobalKey? measureKey;
  final String title;
  final String description;
  final bool isLast;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Container(
        key: measureKey,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.15),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary,
                  letterSpacing: -0.3,
                )),
            const SizedBox(height: 6),
            Text(description,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textSecondary,
                  height: 1.5,
                )),
            const SizedBox(height: 10),
            // 「次へ / OK」ボタン。
            // 旧版は ElevatedButton の primary 塗りで、強調中の CTA
            // （真ん中のお店を探す = 同じピンク）と紛らわしかった。
            // → TextButton + 右矢印にして「説明側のアクション」と一目で分かる
            //   形に変更（被り回避）。
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: onNext,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(isLast ? '閉じる' : '次へ',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    if (!isLast) ...const [
                      SizedBox(width: 4),
                      Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HolePainter extends CustomPainter {
  _HolePainter({
    required this.hole,
    required this.radius,
    required this.overlayColor,
  });
  final Rect? hole;
  final double radius;
  final Color overlayColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = overlayColor;
    // null または 0x0 矩形（target なしステップ）はベタ塗り。
    if (hole == null || hole!.isEmpty) {
      canvas.drawRect(Offset.zero & size, paint);
      return;
    }
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addRect(Offset.zero & size);
    path.addRRect(RRect.fromRectAndRadius(hole!, Radius.circular(radius)));
    canvas.drawPath(path, paint);

    final stroke = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(
        RRect.fromRectAndRadius(hole!, Radius.circular(radius)), stroke);
  }

  @override
  bool shouldRepaint(covariant _HolePainter old) =>
      old.hole != hole ||
      old.radius != radius ||
      old.overlayColor != overlayColor;
}
