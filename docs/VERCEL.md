# نشر نسق على Vercel

يحتوي `vercel-web` على نسخة الويب المجمعة من Flutter، وتعمل دوال API تحت `api/` (بما فيها `api/health.mjs` و`api/[route].mjs` و`api/meta/[action].mjs`) مع التوجيه المحدد في `vercel.json`. اختر جذر المستودع وفرع `main` عند ربط SOCIAL في Vercel.

## إعادة بناء واجهة الويب

بعد تعديل واجهة Flutter، أعد بناء الويب بوضع الإنتاج (`DEMO=false`) وحدّث `vercel-web` قبل الحفظ في Git:

```bash
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run -O2 --dart-define=DEMO=false
cp -r build/web/* vercel-web/
```

تُحفظ صفحات `privacy.html` و`terms.html` و`data-deletion.html` في `web/` و`vercel-web/` معًا حتى لا تُفقد عند إعادة البناء.

## متغيرات البيئة المطلوبة على Vercel

- `DATABASE_URL`: اتصال Neon PostgreSQL (شغّل `pnpm db:migrate` أول مرة؛ الدالة تنفّذ `ensureSchema` أيضًا).
- `WHYSMS_TOKEN` و`WHYSMS_SENDER_ID`: بيانات مزوّد رسائل التحقق WhySMS.
- `WHYSMS_OTP_TEMPLATE` و`WHYSMS_DLT_TEMPLATE_ID`: اختياريان حسب إعداد حساب WhySMS.
- `META_APP_ID` و`META_APP_SECRET`: بيانات تطبيق Meta.
- `META_REDIRECT_URI`: رابط العودة `https://<your-domain>/meta/callback` (مطابق للوحة Meta؛ في حال غيابه يستخدم الخادم نفس النطاق تلقائيًا).
- `SOCIAL_TOKEN_ENCRYPTION_KEY`: 64 حرفًا بصيغة hex (32 بايت لتشفير رموز الربط بـ AES-256-GCM).
- `META_GRAPH_API_VERSION`: اختياري (الافتراضي `v27.0`).

## حدود الربط الحالي

- النشر والمزامنة والرد تعمل حاليًا لصفحات Facebook (نصوص فقط، مع جدولة بحد أدنى 10 دقائق مقدمًا).
- حسابات Instagram تُربط عبر OAuth، لكن النشر وقراءة الوارد والرد على Instagram ومنصة X غير منفّذة بعد.
- حفظ المسودات يحافظ على المنشورات المنشورة والمجدولة على الخادم دون مسحها أو رفض التعديل.
