import 'package:flutter/foundation.dart';

/// معرّف عميل الويب (Web client ID) من مشروع Google Cloud الخاص بالتطبيق.
///
/// ليس سرًّا، ويُكتب هنا بعد إنشائه (الخطوات في docs/google-setup.md).
/// ما دام فارغًا لا يظهر الدخول بحساب غوغل في التطبيق.
const googleServerClientId = String.fromEnvironment(
  'GOOGLE_SERVER_CLIENT_ID',
  defaultValue: '',
);

/// الدخول مهيأ لأندرويد. يحتاج iOS إلى معرّف عميل خاص به عند تجهيز نسخته.
bool get googleSignInAvailable =>
    googleServerClientId.isNotEmpty &&
    !kIsWeb &&
    defaultTargetPlatform == TargetPlatform.android;
