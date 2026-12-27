# إعداد الدخول بحساب غوغل

يُجرى مرة واحدة من حساب مالك التطبيق في [Google Cloud](https://console.cloud.google.com)، وهو مجاني.

1. **المشروع**: أنشئ مشروعًا باسم `Qiraat Mushaf` من [صفحة المشاريع](https://console.cloud.google.com/projectcreate).
2. **واجهة Drive**: فعّل [Google Drive API](https://console.cloud.google.com/apis/library/drive.googleapis.com) للمشروع.
3. **شاشة الموافقة**: من [Google Auth Platform](https://console.cloud.google.com/auth/overview) اضغط Get started، واكتب اسم التطبيق وبريد الدعم، واختر **External**.
4. **الإذن**: من [Data Access](https://console.cloud.google.com/auth/scopes) أضف `https://www.googleapis.com/auth/drive.appdata` وحده. تصنفه غوغل إذنًا غير حساس.
5. **عميل أندرويد**: من [Clients](https://console.cloud.google.com/auth/clients) أنشئ عميلًا نوعه **Android**:
   - اسم الحزمة: `com.yaser2003.quran_qiraat`
   - بصمة SHA-1: `6B:C4:14:4A:4E:C8:31:1A:2C:3B:A1:FD:48:3A:8A:08:80:04:64:D5`
6. **عميل الويب**: أنشئ عميلًا ثانيًا نوعه **Web application** دون تعبئة أي روابط. معرّفه (Client ID، ينتهي بـ `apps.googleusercontent.com`) هو ما يحتاجه التطبيق. السر (Client secret) لا يُستعمل ولا يُشارك.
7. **النشر**: من [Audience](https://console.cloud.google.com/auth/audience) اضغط **Publish app**. في وضع Testing لا يدخل إلا من تضيفهم، وينتهي إذنهم بعد سبعة أيام.

ثم يوضع معرّف عميل الويب في `lib/data/google_config.dart` (قيمة `defaultValue`)، أو يُمرَّر عند البناء:

```bash
flutter build apk --release --dart-define=GOOGLE_SERVER_CLIENT_ID=<المعرّف>
```

ما دام المعرّف فارغًا لا يظهر الدخول في التطبيق.

## عند النشر في المتاجر

- **Google Play**: يعيد Play توقيع التطبيق بمفتاحه، فيلزم عميل أندرويد آخر ببصمة SHA-1 المعروضة في Play Console (App integrity).
- **iOS**: يلزم عميل من نوع iOS، وإضافة معرّفه إلى `Info.plist`، ثم توسيع `googleSignInAvailable`.
- يلزم رابط لسياسة خصوصية تذكر أن البيانات تُحفظ في Google Drive الخاص بالقارئ.

## ما يُحفظ

ملف واحد `qiraat-data.json` في مساحة التطبيق المخفية على Drive القارئ: الإعدادات، والروايات المختارة، ومواضع القراءة، والعلامات المرجعية، والكلمات المعلّمة. لا يمر بخادم لنا، ولا يستطيع التطبيق رؤية ملفات القارئ الأخرى. قواعد الدمج بين الأجهزة في `lib/data/reader_data.dart`.
