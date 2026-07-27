// TDD Red フェーズ
// Cycle 80: 死蔵された legacy `restaurant_cache` ルールを `if false` 閉塞する
//           (Security ISSUE-2 / 4 サイクル連続指摘の解消)
//
// 問題:
//   firestore.rules:93-96 の legacy `restaurant_cache` ブロックは
//     allow read: if true;                  // 旧 5 枚分 Photo URL = 課金経路を全公開
//     allow write: if request.auth != null; // 形状検証ゼロ = 汚染出口
//   のまま生存している。一方で:
//     - クライアントは restaurant_cache_service.dart で `restaurant_cache_v3`
//       のみ使用（_collection）。
//     - lib/ ・ functions/src/ に裸 `'restaurant_cache'` コレクション参照は 0 件。
//   つまり legacy `restaurant_cache` は **死蔵** コレクションでありながら、
//   隣の v3 が Cycle 61 で hasOnly() 硬化済みなのに legacy だけ無検証の
//   公開 read + 認証 write で残り、Security が ISSUE-2 として挙げ続けている。
//
// 修正方針（diff は firestore.rules の legacy ブロック 1 箇所のみ）:
//   ブロックは **削除せず温存** したまま、許可を全拒否へ閉塞する:
//     match /restaurant_cache/{document=**} {
//       allow read, write: if false;
//     }
//   （ブロックを残すのは「閉塞は意図的」を rules 上で明示し、将来 v3 の
//    パスパラメータ評価や名前衝突で意図せず復活しないようにするため。
//    実効は default deny と同じ if false。）
//
// テスト戦略（flutter_test のみ・静的解析。helper は Cycle 56 集約を再利用）:
//   [AC1] legacy `restaurant_cache` が `allow read, write: if false` で閉塞 (Red)
//   [AC2] legacy ブロックに公開 read / 認証 write の開放が一切残らない (Red)
//   [AC3] legacy パスは削除されず温存される（閉塞であって撤去ではない）
//   [AC4] 隣の restaurant_cache_v3 は非接触（公開 read + hasOnly 硬化 write 維持）
//   [AC5] legacy `restaurant_cache` コレクションが死蔵である裏取り
//         （lib/・functions/src/ に裸 `'restaurant_cache'` 参照 0 件）

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/firestore_rules_helpers.dart';

void main() {
  group('セキュリティ — legacy restaurant_cache 閉塞 (Cycle 80)', () {
    late String rulesContent;

    setUp(() {
      final file = File('firestore.rules');
      if (!file.existsSync()) {
        fail('firestore.rules が存在しません。');
      }
      rulesContent = file.readAsStringSync();
    });

    // ────────────────────────────────────────────────────────────────
    // [AC1] 閉塞の本体（Red になる本丸）
    // ────────────────────────────────────────────────────────────────
    test(
        'legacy restaurant_cache が allow read, write: if false のとき '
        '死蔵コレクションへの全アクセスが拒否される', () {
      final block = extractMatchBlock(rulesContent, 'restaurant_cache');
      expect(
        block,
        isNotNull,
        reason: 'legacy `restaurant_cache` の match ブロックが見つかりません。',
      );

      final normalized = normalizeWhitespace(block!);

      expect(
        normalized.contains('allow read, write: if false') ||
            normalized.contains('allow write, read: if false'),
        isTrue,
        reason: 'legacy `restaurant_cache` が `if false` で閉塞されていません。\n'
            '\n'
            'このコレクションは死蔵（クライアント・Functions のどちらからも'
            '参照されない）でありながら、\n'
            '  allow read: if true;                 ← 旧 Photo URL を全公開（課金経路）\n'
            '  allow write: if request.auth != null; ← 形状検証なし（汚染出口）\n'
            'のまま生存している。隣の restaurant_cache_v3 は Cycle 61 で硬化済み。\n'
            '\n'
            '修正: ブロックは温存したまま許可を全拒否へ閉塞する:\n'
            '  match /restaurant_cache/{document=**} {\n'
            '    allow read, write: if false;\n'
            '  }\n'
            '\n'
            '現在のブロック内容:\n$block',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC2] 公開 read / 認証 write の開放が残っていないこと（Red）
    // ────────────────────────────────────────────────────────────────
    test(
        'legacy restaurant_cache に公開 read / 認証 write が残っていないとき '
        'キャッシュ汚染とPhoto URL課金経路の漏れが塞がれる', () {
      final block = extractMatchBlock(rulesContent, 'restaurant_cache');
      expect(block, isNotNull);
      final normalized = normalizeWhitespace(block!);

      final hasOpenRead = normalized.contains('allow read: if true') ||
          normalized.contains('allow read, write: if true') ||
          normalized.contains('allow write, read: if true');
      final hasAuthWrite =
          normalized.contains('allow write: if request.auth') ||
              normalized.contains('allow read: if request.auth');

      expect(
        hasOpenRead || hasAuthWrite,
        isFalse,
        reason: 'legacy `restaurant_cache` に開放ポリシーが残存しています。\n'
            '  公開 read (`if true`)        : ${hasOpenRead ? "残存" : "なし"}\n'
            '  認証 write (`if request.auth`): ${hasAuthWrite ? "残存" : "なし"}\n'
            '\n'
            '死蔵コレクションなので read/write 共に `if false` でなければならない。\n'
            '\n'
            'ブロック内容:\n$block',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC3] 閉塞であって撤去ではない — パスは温存する
    // ────────────────────────────────────────────────────────────────
    test(
        'legacy restaurant_cache のパス定義が温存されているとき '
        '閉塞の意図が rules 上で明示され続ける', () {
      // セグメント完全一致トークン `/restaurant_cache/`（末尾スラッシュ）は
      // `restaurant_cache_v3` にはマッチしない。
      final hasLegacyPath = rulesContent.contains('/restaurant_cache/');

      expect(
        hasLegacyPath,
        isTrue,
        reason: 'legacy `restaurant_cache` のパス定義が firestore.rules から'
            '消えています。\n'
            '\n'
            '本タスクは「if false 閉塞」であり「ブロック撤去」ではない。\n'
            'ブロックを残すことで「この legacy は意図的に全拒否している」と\n'
            'rules 上で明示し、将来の名前衝突・パスパラメータ評価での意図せぬ\n'
            '復活を防ぐ。撤去せず温存すること。\n'
            '\n'
            '現在の firestore.rules:\n$rulesContent',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC4] 隣の restaurant_cache_v3 は非接触（巻き込み閉塞の防止）
    // ────────────────────────────────────────────────────────────────
    test(
        'restaurant_cache_v3 が公開 read + hasOnly 硬化 write を維持するとき '
        'legacy 閉塞が現行キャッシュを巻き込んでいない', () {
      final v3Block = extractMatchBlock(rulesContent, 'restaurant_cache_v3');
      expect(
        v3Block,
        isNotNull,
        reason: 'restaurant_cache_v3 の match ブロックが見つかりません。'
            'legacy 閉塞で現行キャッシュまで壊していないか確認してください。',
      );

      final normalized = normalizeWhitespace(v3Block!);

      // v3 はクライアント現行キャッシュ。公開 read は維持（キャッシュヒット）。
      expect(
        normalized.contains('allow read: if true'),
        isTrue,
        reason: 'restaurant_cache_v3 の公開 read が壊れています。\n'
            'legacy `restaurant_cache` の閉塞が v3 を巻き込んではいけません。\n'
            '\n'
            'v3 ブロック内容:\n$v3Block',
      );

      // v3 の write は Cycle 61 の hasOnly() 形状硬化を維持。
      expect(
        normalized.contains('allow write: if request.auth') &&
            normalized.contains('.keys().hasOnly') &&
            normalized.contains("'restaurants'") &&
            normalized.contains("'cached_at'"),
        isTrue,
        reason: 'restaurant_cache_v3 の write 形状硬化（hasOnly）が壊れています。\n'
            'legacy 閉塞のスコープは legacy ブロック 1 箇所のみ。v3 は非接触。\n'
            '\n'
            'v3 ブロック内容:\n$v3Block',
      );
    });

    // ────────────────────────────────────────────────────────────────
    // [AC5] legacy が死蔵である裏取り（閉塞が安全である根拠）
    // ────────────────────────────────────────────────────────────────
    test(
        'lib/・functions/src/ に裸 restaurant_cache コレクション参照が無いとき '
        'legacy 閉塞がアプリの動作を壊さない', () {
      // 現行クライアントは restaurant_cache_v3 のみ使用していることの確認。
      final serviceFile =
          File('lib/services/restaurant_cache_service.dart');
      expect(serviceFile.existsSync(), isTrue,
          reason: 'lib/services/restaurant_cache_service.dart が存在しません。');
      final serviceContent = serviceFile.readAsStringSync();
      expect(
        serviceContent.contains("'restaurant_cache_v3'") ||
            serviceContent.contains('"restaurant_cache_v3"'),
        isTrue,
        reason: 'クライアントが restaurant_cache_v3 を使用していません。'
            '前提（v3 移行済み）が崩れています。',
      );

      // lib/ ・ functions/src/ の .dart / .ts を走査し、裸の
      // クォート済み `restaurant_cache`（_v3 でない）参照が無いことを確認。
      final offenders = <String>[];
      final quotedBare = RegExp(
        r'''['"]restaurant_cache['"]''',
      );
      for (final dir in ['lib', 'functions/src']) {
        final root = Directory(dir);
        if (!root.existsSync()) continue;
        for (final entity in root.listSync(recursive: true)) {
          if (entity is! File) continue;
          if (!(entity.path.endsWith('.dart') ||
              entity.path.endsWith('.ts'))) {
            continue;
          }
          final src = entity.readAsStringSync();
          for (final line in src.split('\n')) {
            if (quotedBare.hasMatch(line)) {
              offenders.add('${entity.path}: ${line.trim()}');
            }
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: '裸 `restaurant_cache` コレクション参照が残っています。\n'
            '死蔵前提が崩れており、legacy を閉塞するとこれらが全拒否で\n'
            '壊れます。閉塞前に参照を v3 へ移行するか、閉塞を見送ること。\n'
            '\n'
            '検出箇所:\n  ${offenders.join('\n  ')}',
      );
    });
  });
}
