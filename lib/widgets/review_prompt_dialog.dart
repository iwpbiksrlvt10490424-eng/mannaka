import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../utils/share_utils.dart';

/// 5回目の検索を完了したユーザーに出すレビュー誘導ダイアログ。
///
/// 設計方針:
/// - 押し売りせず、ユーザーが Aimachi を実際に使った後（価値を感じたあと）
///   にだけ出る。NotificationService がカウントを保持する。
/// - ボタンは 2 つだけ。「レビューを書く」「あとで」。
/// - "あとで" を選んでも再勧誘はしない（NotificationService 側で 1 度きり）。
/// - itms-apps スキームで App Store のレビュー欄を直接開く。
Future<void> showReviewPromptDialog(BuildContext context) async {
  HapticFeedback.lightImpact();
  await showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      backgroundColor: Colors.white,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Icon(Icons.favorite_rounded,
                  color: AppColors.primary, size: 28),
            ),
            const SizedBox(height: 14),
            const Text(
              'Aimachi の使い心地',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.3,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              '集合場所決めの相棒として使っていただけているなら、\n'
              'App Store でレビューをいただけると今後の開発の励みになります。',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.6,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: ElevatedButton(
                onPressed: () async {
                  HapticFeedback.selectionClick();
                  Navigator.of(ctx).pop();
                  final native = Uri.parse(ShareUtils.appStoreReviewUrl);
                  if (await canLaunchUrl(native)) {
                    await launchUrl(native,
                        mode: LaunchMode.externalApplication);
                    return;
                  }
                  final fallback = Uri.parse(
                      '${ShareUtils.appStoreUrl}?action=write-review');
                  if (await canLaunchUrl(fallback)) {
                    await launchUrl(fallback,
                        mode: LaunchMode.externalApplication);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('レビューを書く',
                    style: TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.of(ctx).pop();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textTertiary,
                minimumSize: const Size.fromHeight(40),
              ),
              child: const Text('あとで',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ),
    ),
  );
}
