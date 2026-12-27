import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'cloud_auth.dart';
import 'drive_file.dart';
import 'reader_data.dart';

enum CloudError {
  /// لا اتصال، أو خطأ مؤقت في غوغل.
  network,

  /// سُحب الإذن أو لم يُمنح، ولا بد من الدخول مرة أخرى.
  permission,

  /// بيانات الحساب تالفة أو من نسخة أحدث من التطبيق.
  unreadable,
}

/// يحفظ بيانات القارئ في حسابه على غوغل ويستعيدها منه.
///
/// التطبيق يعمل كاملًا دون حساب ودون إنترنت، والمزامنة تجري في الخلفية: عند
/// فتح التطبيق والعودة إليه، وبعد كل تغيير بقليل، وعند مغادرته.
class CloudSync extends ChangeNotifier with WidgetsBindingObserver {
  CloudSync({
    required this.prefs,
    required this.auth,
    required this.drive,
    required this.onRestored,
  });

  final SharedPreferences prefs;
  final CloudAuth auth;
  final DriveFile drive;

  /// كُتبت على الجهاز بيانات جاءت من الحساب، فتُعاد قراءتها.
  final VoidCallback onRestored;

  static const _emailKey = 'cloud_email';
  static const _nameKey = 'cloud_name';
  static const _syncedAtKey = 'cloud_synced_at';
  static const _baseKey = 'cloud_base';
  static const _baseEmailKey = 'cloud_base_email';

  static const _saveDelay = Duration(seconds: 30);
  static const _refreshAfter = Duration(minutes: 5);

  Timer? _timer;
  Future<void>? _running;
  bool _signingIn = false;
  CloudError? _error;

  /// الحساب المرتبط بالتطبيق، أو null.
  CloudAccount? get account {
    final email = prefs.getString(_emailKey);
    return email == null
        ? null
        : CloudAccount(email, prefs.getString(_nameKey));
  }

  /// جارٍ الدخول أو المزامنة.
  bool get busy => _signingIn || _running != null;

  /// خطأ آخر محاولة، أو null إن نجحت.
  CloudError? get error => _error;

  DateTime? get syncedAt {
    final ms = prefs.getInt(_syncedAtKey);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// يتابع دورة حياة التطبيق ويزامن الحساب المرتبط، إن وُجد.
  void start() {
    WidgetsBinding.instance.addObserver(this);
    sync();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (_dirty) sync();
    } else if (state == AppLifecycleState.resumed) {
      final last = syncedAt;
      if (last == null || DateTime.now().difference(last) > _refreshAfter) {
        sync();
      }
    }
  }

  /// يُستدعى عند كل تغيير في بيانات القارئ: يحفظها في الحساب بعد قليل.
  void localChanged() {
    if (account == null || (_timer?.isActive ?? false)) return;
    _timer = Timer(_saveDelay, () {
      if (_dirty) sync();
    });
  }

  bool get _dirty {
    if (account == null) return false;
    final base = _base;
    return base == null || !sameOnDevice(base, readReaderData(prefs));
  }

  /// آخر ما اتفق عليه الجهاز وهذا الحساب.
  ReaderData? get _base {
    final saved = prefs.getString(_baseKey);
    if (saved == null || prefs.getString(_baseEmailKey) != account?.email) {
      return null;
    }
    try {
      return decodeReaderData(saved);
    } on FormatException {
      return null; // من نسخة أخرى من التطبيق
    }
  }

  /// يدخل بالحساب ثم يستعيد بياناته. لا يفعل شيئًا إن أغلق القارئ النافذة.
  Future<void> signIn() async {
    if (_signingIn) return;
    _signingIn = true;
    _error = null;
    notifyListeners();
    try {
      final user = await auth.signIn();
      await _running; // مزامنة سابقة تنتهي قبل تغيير الحساب
      await prefs.setString(_emailKey, user.email);
      await (user.name == null
          ? prefs.remove(_nameKey)
          : prefs.setString(_nameKey, user.name!));
      if (prefs.getString(_baseEmailKey) != user.email) {
        await prefs.remove(_syncedAtKey);
      }
      await sync();
    } on SignInCanceled {
      // لا خطأ: القارئ عدل عن الدخول.
    } catch (e) {
      debugPrint('تعذّر الدخول: $e');
      _error = CloudError.network;
    } finally {
      _signingIn = false;
      notifyListeners();
    }
  }

  /// يحفظ ما لم يُحفظ ثم يفصل الحساب. تبقى البيانات على الجهاز وفي الحساب.
  Future<void> signOut() async {
    _timer?.cancel();
    if (_dirty) await sync();
    await _running;
    await prefs.remove(_emailKey);
    await prefs.remove(_nameKey);
    _error = null;
    notifyListeners();
    // فشله لا يمنع الخروج: لم يعد التطبيق يستعمل الحساب.
    await auth.signOut().catchError((Object e) => debugPrint('$e'));
  }

  /// يزامن الجهاز والحساب. الاستدعاء أثناء مزامنة جارية ينتظرها.
  Future<void> sync() {
    if (account == null) return Future.value();
    return _running ??= _sync().whenComplete(() {
      _running = null;
      notifyListeners();
    });
  }

  Future<void> _sync() async {
    // دون انتظار: يكتمل تسجيل _running أولًا فتعرف الواجهة أنه مشغول.
    await null;
    notifyListeners();
    try {
      final email = account!.email;
      try {
        await _exchange(await _token(email));
      } on DriveUnauthorized {
        // رمز منتهٍ من ذاكرة خدمات غوغل: يُطلب جديد ويُعاد مرة واحدة.
        await _exchange(await _token(email));
      }
      _error = null;
      await prefs.setInt(_syncedAtKey, DateTime.now().millisecondsSinceEpoch);
    } on DriveUnauthorized {
      _error = CloudError.permission;
    } on DrivePermissionDenied {
      _error = CloudError.permission;
    } on FormatException catch (e) {
      debugPrint('$e');
      _error = CloudError.unreadable;
    } catch (e) {
      debugPrint('تعذّرت المزامنة: $e');
      _error = CloudError.network;
    }
  }

  Future<String> _token(String email) async =>
      await auth.token(email) ?? (throw DrivePermissionDenied());

  Future<void> _exchange(String token) async {
    try {
      final file = await drive.read(token);
      final remote = file == null
          ? <String, Object>{}
          : decodeReaderData(file.content);
      // من القراءة إلى الكتابة دون انتظار، فلا يضيع ما يغيّره القارئ بينهما.
      final local = readReaderData(prefs);
      final merged = mergeReaderData(
        // حُذف الملف من الحساب: يُعاد رفعه، ولا يُعد حذفًا لبيانات القارئ.
        base: file == null ? null : _base,
        local: local,
        remote: remote,
      );
      final saved = writeReaderData(prefs, current: local, next: merged);
      if (!sameOnDevice(local, merged)) onRestored();
      await saved;
      final content = encodeReaderData(merged);
      if (file == null || !sameReaderData(remote, merged)) {
        await drive.write(token, file?.id, content);
      }
      await prefs.setString(_baseKey, content);
      await prefs.setString(_baseEmailKey, account!.email);
    } on DriveUnauthorized {
      await auth.discardToken(token);
      rethrow;
    }
  }
}

/// يتيح حالة الحساب للشاشات. غير موجود إن لم يكن الدخول مهيأً في هذه النسخة.
class CloudScope extends InheritedNotifier<CloudSync> {
  const CloudScope({super.key, CloudSync? cloud, required super.child})
    : super(notifier: cloud);

  static CloudSync? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CloudScope>()?.notifier;
}
