import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart'
    show
        AuthorizationRequestDetails,
        ClientAuthorizationTokensForScopesParameters,
        GoogleSignInPlatform;

import 'google_config.dart';

/// حساب غوغل الذي دخل به القارئ.
class CloudAccount {
  const CloudAccount(this.email, [this.name]);
  final String email;
  final String? name;
}

/// أغلق القارئ نافذة الدخول، فلا يُعرض له خطأ.
class SignInCanceled implements Exception {}

/// الدخول بالحساب والحصول على إذن مساحة التطبيق في Google Drive.
abstract class CloudAuth {
  /// يعرض نافذة اختيار الحساب ثم طلب الإذن.
  /// يرمي [SignInCanceled] إن أغلقها القارئ.
  Future<CloudAccount> signIn();

  /// رمز الوصول لحساب سبق الإذن له، دون أي نافذة. null إن سُحب الإذن.
  Future<String?> token(String email);

  /// يُسقط رمزًا رفضه غوغل، ليُطلب غيره.
  Future<void> discardToken(String token);

  Future<void> signOut();
}

class GoogleCloudAuth implements CloudAuth {
  /// مساحة مخفية خاصة بالتطبيق: لا يرى التطبيق بها شيئًا من ملفات القارئ.
  static const _scopes = ['https://www.googleapis.com/auth/drive.appdata'];

  Future<void>? _init;

  Future<void> _ready() => _init ??= GoogleSignIn.instance
      .initialize(serverClientId: googleServerClientId)
      .catchError((Object e) {
        _init = null; // يسمح بإعادة المحاولة
        throw e;
      });

  @override
  Future<CloudAccount> signIn() async {
    await _ready();
    try {
      final user = await GoogleSignIn.instance.authenticate(scopeHint: _scopes);
      await user.authorizationClient.authorizeScopes(_scopes);
      return CloudAccount(user.email, user.displayName);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) throw SignInCanceled();
      rethrow;
    }
  }

  /// يُطلب الرمز بالبريد المحفوظ مباشرة: `attemptLightweightAuthentication`
  /// قد تفتح نافذة اختيار الحساب عند كل تشغيل.
  @override
  Future<String?> token(String email) async {
    await _ready();
    final tokens = await GoogleSignInPlatform.instance
        .clientAuthorizationTokensForScopes(
          ClientAuthorizationTokensForScopesParameters(
            request: AuthorizationRequestDetails(
              scopes: _scopes,
              userId: null,
              email: email,
              promptIfUnauthorized: false,
            ),
          ),
        );
    return tokens?.accessToken;
  }

  @override
  Future<void> discardToken(String token) => GoogleSignIn
      .instance
      .authorizationClient
      .clearAuthorizationToken(accessToken: token);

  @override
  Future<void> signOut() async {
    await _ready();
    await GoogleSignIn.instance.signOut();
  }
}
