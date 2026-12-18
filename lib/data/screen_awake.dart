import 'package:flutter/services.dart';

/// إبقاء الشاشة مضاءة، عبر FLAG_KEEP_SCREEN_ON في MainActivity.
class ScreenAwake {
  ScreenAwake._();

  static const _channel = MethodChannel('qiraat/screen');

  /// الإعداد الذي اختاره المستخدم، ويُعاد إليه بعد انتهاء التحميل.
  static bool userChoice = true;
  static bool _downloading = false;

  static Future<void> setUserChoice(bool on) {
    userChoice = on;
    return _apply();
  }

  /// أثناء تحميل البيانات تبقى الشاشة مضاءة أيًّا كان الإعداد، لأن انطفاءها
  /// قد يوقف التحميل.
  static Future<void> setDownloading(bool on) {
    _downloading = on;
    return _apply();
  }

  static Future<void> _apply() async {
    try {
      await _channel.invokeMethod<void>('keepOn', userChoice || _downloading);
    } on MissingPluginException {
      // غير متاح في هذه المنصة (الويب والاختبارات).
    }
  }
}
