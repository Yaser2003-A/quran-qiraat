import 'package:material_ui/material_ui.dart';

import '../data/cloud_sync.dart';
import '../theme.dart';
import 'mushaf_page_view.dart' show arabicDigits;

/// حساب غوغل: زر الدخول، أو الحساب المرتبط وحالة حفظ بياناته.
/// لا يُعرض إلا إن كان [CloudScope] يحمل حسابًا مهيأ.
class AccountView extends StatelessWidget {
  const AccountView({super.key, this.canManage = true});

  /// يعرض أزرار المزامنة والخروج. تُخفى في شاشة أول تشغيل.
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    final cloud = CloudScope.of(context)!;
    final account = cloud.account;
    final error = cloud.error;

    if (account == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _GoogleButton(
            label: cloud.busy ? 'جارٍ الدخول…' : 'الدخول بحساب غوغل',
            onTap: cloud.busy ? null : cloud.signIn,
          ),
          if (error != null) ...[
            const SizedBox(height: 6),
            Text(
              'تعذّر الدخول. تحقق من الاتصال ثم أعد المحاولة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: c.khilaf),
            ),
          ],
        ],
      );
    }

    final needsSignIn = error == CloudError.permission;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      account.name ?? 'حساب غوغل',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      account.email,
                      textDirection: TextDirection.ltr,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: c.muted),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _status(cloud),
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.5,
                        color: error == null || cloud.busy ? c.muted : c.khilaf,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (cloud.busy)
                SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: c.gold,
                  ),
                )
              else
                Icon(
                  error == null
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                  color: error == null ? c.gold : c.khilaf,
                  size: 26,
                ),
            ],
          ),
          if (canManage || error != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _PlainButton(
                    label: needsSignIn
                        ? 'الدخول من جديد'
                        : error != null
                        ? 'إعادة المحاولة'
                        : 'مزامنة الآن',
                    onTap: cloud.busy
                        ? null
                        : needsSignIn
                        ? cloud.signIn
                        : cloud.sync,
                  ),
                ),
                if (canManage) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _PlainButton(
                      label: 'تسجيل الخروج',
                      onTap: cloud.busy ? null : cloud.signOut,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }

  String _status(CloudSync cloud) {
    if (cloud.busy) {
      return cloud.syncedAt == null
          ? 'جارٍ استعادة بياناتك…'
          : 'جارٍ مزامنة بياناتك…';
    }
    return switch (cloud.error) {
      CloudError.network => 'تعذّرت المزامنة. بياناتك محفوظة على الجهاز.',
      CloudError.permission =>
        'يلزم الإذن بحفظ البيانات في حسابك. ادخل من جديد ووافق عليه.',
      CloudError.unreadable =>
        'تعذّرت قراءة بيانات حسابك. حدّث التطبيق ثم أعد المحاولة.',
      null => switch (cloud.syncedAt) {
        null => 'لم تُحفظ بياناتك بعد',
        final at => canManage ? 'آخر حفظ: ${_ago(at)}' : 'بياناتك جاهزة',
      },
    };
  }

  static String _ago(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return 'الآن';
    if (d.inHours < 1) return 'قبل ${arabicDigits(d.inMinutes)} د';
    if (d.inDays < 1) return 'قبل ${arabicDigits(d.inHours)} س';
    return '${arabicDigits(at.year)}/${arabicDigits(at.month)}/'
        '${arabicDigits(at.day)}';
  }
}

/// زر بشعار غوغل على خلفية بيضاء، كما تشترط غوغل لزر الدخول.
class _GoogleButton extends StatelessWidget {
  const _GoogleButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: AppColors.ink,
          disabledForegroundColor: AppColors.muted,
          side: const BorderSide(color: AppColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Image.asset('assets/google/g.png', width: 20, height: 20),
            const SizedBox(width: 10),
            Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlainButton extends StatelessWidget {
  const _PlainButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).extension<MushafColors>()!;
    return SizedBox(
      height: 44,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          foregroundColor: c.ink,
          disabledForegroundColor: c.muted,
          side: BorderSide(color: c.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        onPressed: onTap,
        child: Text(label, style: const TextStyle(fontSize: 14)),
      ),
    );
  }
}
