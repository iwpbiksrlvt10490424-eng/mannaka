import 'package:firebase_auth/firebase_auth.dart';

/// Firebase Auth のUIDを返す。
/// 匿名ログインが無効な場合はデバイス固有IDにフォールバック。
Future<String> ensureUid() async {
  // 既にログイン済みならそのUIDを使う
  final user = FirebaseAuth.instance.currentUser;
  if (user != null) return user.uid;

  // 匿名サインインを試みる
  try {
    final cred = await FirebaseAuth.instance.signInAnonymously();
    return cred.user!.uid;
  } catch (_) {
    // バグ13対応(ダミー値禁止): 偽UIDを返さない。
    // 旧実装の device_xxx は firestore.rules (request.auth必須) で必ず
    // permission-denied になる「機能しない嘘の値」で、全クラウド機能の
    // 無音失敗を隠蔽していた。失敗は失敗として呼び出し側に伝える。
    rethrow;
  }
}
