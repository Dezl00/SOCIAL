# نسق | Nasaq

مشروع Flutter بواجهة عربية وإنجليزية لإدارة صفحات عدة شركات. يحتوي على خادم محلي مستقل ومكتبة صور تجريبية. اسم نسق ومعرّفات الحزمة أولية.

- [تدقيق الشاشات والأدوار ومراجعة ما قبل الإطلاق](docs/UX-AUDIT.md)
- [مراحل ربط الهاتف والمنصات](docs/INTEGRATIONS.md)
- [نشر واجهة الويب على Vercel](docs/VERCEL.md)
- [تجهيز الاستضافة وبدء اختبارات التكامل](deployment/PRODUCTION.md)
- [معرض الشاشات](docs/screens/index.html) و[تقرير التحقق](docs/VERIFICATION.md)

## معاينة الويب

بعد البناء، شغّل الخادم باستخدام Node.js 24 من جذر المشروع. يعتمد على الوحدات المدمجة وSQLite فقط.

```powershell
node server/api.mjs
```

- [الدخول](http://127.0.0.1:4173/)
- [معاينة ببيانات محلية](http://127.0.0.1:4173/?demo=1)

يمكن التبديل بين الشركتين بالضغط على اسم الشركة. الخروج متاح من الإعدادات ويعيدك إلى تسجيل الهاتف. المعاينة لا تنشر ولا ترسل أي محتوى لخارج الجهاز. استخدم بيانات اختبار فقط. إذا كان الخادم يعمل بالفعل لا تشغّل نسخة ثانية على نفس المنفذ.

## تجهيز بيئة اختبار الاستضافة

راجع [دليل النشر التجريبي](deployment/PRODUCTION.md) وملفات `deployment/`. يجب تعيين `WHYSMS_TOKEN` و`WHYSMS_SENDER_ID=VERIFYX` في مخزن أسرار الاستضافة. لا توجد قيمة مفتاح محفوظة في المشروع. يبدأ وضع الإنتاج بلا بيانات المعاينة، ويحتاج خادمًا بعنوان HTTPS صالحًا لاختبار تسجيل الهاتف على أجهزتك.

لإنشاء نسخة ويب مرتبطة بالخادم نفسه من دون بيانات تجريبية، استخدم `flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run -O2 --dart-define=DEMO=false`. تشغيل تطبيقات المنصات الاجتماعية واختبارها يحتاج مفاتيحها وموافقاتها بشكل مستقل.

## البناء

استخدم Flutter stable مع Dart 3.11 أو أحدث. النسخة المستخدمة في التطوير Flutter 3.47.9 مع Dart 3.13.7. لا يحتاج تشغيل ملفات الويب المجمعة إلى Flutter. نسخة الهاتف تحتاج عنوان API على HTTPS دون الجزء /api.

```powershell
flutter pub get
flutter test
node --test server/api.test.mjs server/whysms.test.mjs
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run -O2
flutter run --dart-define=API_URL=https://app.example.com
flutter build apk --debug --dart-define=API_URL=https://app.example.com
```

لبناء iOS استخدم macOS وXcode مع SDK يدعم iOS 26 وعيّن فريق التوقيع الخاص بك. لتجهيز تطبيق فعلي عطّل المعاينة باستخدام --dart-define=DEMO=false مع ضبط عنوان الخادم واستكمال خطوات الإطلاق. احذف أي بيانات تجربة سابقة من جهاز الاختبار قبل استخدامه مع عملاء.

## تجربة تسجيل الهاتف محليًا

شغّل خادمًا تجريبيًا منفصلًا على منفذ آخر عند الحاجة. لا تستخدم أرقام أشخاص حقيقيين. وضع الاختبار يطبع الرمز في نافذة الخادم فقط.

```powershell
$env:PORT = '4174'
$env:LOCAL_OTP = '1'
node server/api.mjs
```

افتح http://127.0.0.1:4174/ وأدخل رقمًا تجريبيًا بمفتاح الدولة. ادخل من نافذة خاصة منفصلة برقم ثانٍ لتجربة عضوية الفريق. أوقف خادم التجربة بعد الانتهاء وأزل متغير LOCAL_OTP. في الوضع العادي لا تُنشأ جلسة حتى ينجح مزود الهاتف. يستخدم هذا الوضع قاعدة بيانات منفصلة باسم sandbox.sqlite.

## تسجيل الهاتف برسالة SMS عبر WhySMS

1. أنشئ ملف server/.env من [النموذج](server/whysms.env.example) إذا لم يكن موجودًا. احتفظ به على الخادم فقط. ألغِ أي مفتاح تمت مشاركته وولّد بديلًا من [لوحة WhySMS](https://bulk.whysms.com/developers).
2. اكتب المفتاح الجديد في WHYSMS_TOKEN وتأكد من أن قيمة WHYSMS_SENDER_ID هي VERIFYX كما في النموذج. اترك LOCAL_OTP=0. إذا كان حسابك يتطلب قالبًا، طابق نص WHYSMS_OTP_TEMPLATE مع القالب وضع ‎{code}‎ مرة واحدة. املأ WHYSMS_DLT_TEMPLATE_ID فقط عند الحاجة.
3. شغّل الخادم ثم افتح [تسجيل الدخول](http://127.0.0.1:4173/) واستخدم رقم اختبار مصرحًا به. الطلب الحقيقي قد يُخصم من الرصيد. جرى التحقق من الإرسال بمحاكاة استجابات المزوّد، ويظل استلام رسالة حقيقية بحاجة إلى اختبار.
4. يقرأ الخادم بيانات WhySMS عند كل طلب إرسال. متغيرات بيئة الخادم لها الأولوية على الملف. يلزم إعادة التشغيل لتغيير المنفذ أو وضع الاختبار. راجع [تفاصيل الربط](docs/INTEGRATIONS.md).

## توزيع الملفات

| المسار | الوظيفة |
|---|---|
| lib/main.dart و lib/models.dart | الجلسة والحالة والمزامنة ونموذج بيانات المعاينة |
| lib/kit.dart و lib/shell.dart | مكونات الواجهة والتخطيط المتجاوب |
| lib/entry.dart و lib/settings.dart | الهاتف والدخول السريع والشركات والدعوات والفريق |
| lib/dashboard.dart و lib/publishing.dart و lib/composer.dart | الرئيسية والتقارير والتقويم والمنشورات والمكتبة |
| lib/accounts.dart و lib/inbox.dart | مراحل الربط والوارد والإشعارات |
| ios/Runner/AppDelegate.swift | شريط زجاجي أصلي باستخدام [UIGlassEffect](https://developer.apple.com/documentation/uikit/uiglasseffect) |
| server/api.mjs | الجلسات والشركات والأعضاء والمسودات وتقديم الويب محليًا |
| server/whysms.mjs | إرسال رمز التحقق عبر WhySMS من الخادم |
| web/offline.js | الاحتفاظ بملفات التطبيق على نفس النطاق فقط |
| test/widget_test.dart و server/api.test.mjs | اختبارات الشاشات والتصرفات والأدوار والعزل |
| tool/brand.ps1 | توليد أيقونات نسق على Windows |

## مصادر العرض

الخط من [IBM Plex Sans Arabic](https://github.com/google/fonts/tree/main/ofl/ibmplexsansarabic) وترخيصه مرفق. أيقونات Lucide وFont Awesome من حزم Flutter. صور المشاريع التوضيحية من Unsplash ولا تمثّل أعمال شركة بعينها. [واجهة](https://images.unsplash.com/photo-1600596542815-ffad4c1539a9) و[صالة](https://images.unsplash.com/photo-1600210492486-724fe5c67fb0) و[أبراج](https://images.unsplash.com/photo-1486406146926-c627a92ad1ab) و[مخططات](https://images.unsplash.com/photo-1503387762-592deb58ef4e) و[فيلا](https://images.unsplash.com/photo-1613490493576-7fde63acd811) و[مكتب](https://images.unsplash.com/photo-1497366754035-f200968a6e72).


