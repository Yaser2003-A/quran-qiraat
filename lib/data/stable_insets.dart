import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// هوامش الشاشة التي لا تتغير حين تظهر أشرطة النظام أو تختفي، بخلاف
/// [MediaQueryData.padding]. فلا تتمدد صفحة المصحف عند الدخول إليها، ولا
/// يختلف ارتفاع الشريط السفلي بينها وبين الفهرس والإعدادات.
@immutable
class StableInsets {
  const StableInsets({required this.cutout, required this.bars});

  /// ثقب الكاميرا وحده: هوامش المصحف، حيث أشرطة النظام مخفية.
  final EdgeInsets cutout;

  /// أشرطة النظام مع ثقب الكاميرا، كأنها ظاهرة دائمًا.
  final EdgeInsets bars;

  static const _channel = MethodChannel('qiraat/screen');

  /// يقرأ الهوامش من أندرويد. يعيد null إن لم تُعرف بعد، أو في منصة أخرى.
  static Future<StableInsets?> read(double devicePixelRatio) async {
    try {
      final v = await _channel.invokeListMethod<int>('stableInsets');
      if (v == null) return null;
      EdgeInsets at(int i) =>
          EdgeInsets.fromLTRB(
            v[i].toDouble(),
            v[i + 1].toDouble(),
            v[i + 2].toDouble(),
            v[i + 3].toDouble(),
          ) /
          devicePixelRatio;
      return StableInsets(cutout: at(0), bars: at(4));
    } on MissingPluginException {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is StableInsets && other.cutout == cutout && other.bars == bars;

  @override
  int get hashCode => Object.hash(cutout, bars);
}
