# نشر واجهة نسق على Vercel

يحتوي `vercel-web` على نسخة الويب المجمعة من Flutter. يحدد `vercel.json` مجلد النشر. اختر جذر المستودع وفرع `main` عند ربط SOCIAL في Vercel.

بعد تعديل واجهة Flutter، أعد بناء الويب وحدّث الملفات المجمعة قبل حفظ التغيير في Git:

```powershell
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run -O2 --dart-define=DEMO=false
Copy-Item build/web/* vercel-web -Recurse -Force
```

## بيانات الشركات في Neon

يقرأ خادم Node متغير `DATABASE_URL` عند التشغيل ويستخدم `server/business-store.mjs` لحفظ بيانات الشركات والمنشورات والوسائط في PostgreSQL. عند غياب المتغير يستخدم الخادم SQLite. ينشئ `pnpm db:migrate` الجداول اللازمة عند توفر المتغير.

## حدود النشر الحالي

نشر Vercel الحالي يقدم واجهة الويب فقط. خادم Node وبقية بيانات التشغيل ما زالت تحتاج بيئة تشغيل مناسبة وقاعدة دائمة. لم يتم نشر واجهة API على Vercel، ولذلك لن يعمل تسجيل الهاتف أو ربط الحسابات من الواجهة المنشورة وحدها. بعد توفير عنوان API عامل، يلزم إعادة بناء الويب باستخدام `--dart-define=API_URL=https://your-api.example` وتحديث `vercel-web`.
