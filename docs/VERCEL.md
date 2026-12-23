# نشر واجهة نسق على Vercel

## جداول Neon

يوفر `server/business-store.mjs` عمليات قراءة وحفظ بيانات الشركات عبر PostgreSQL. لم يُوصل بعد بمسارات الخادم الحالية.

تم إنشاء جداول المشروع على Neon. يعرّف `server/migrations/001_initial.sql` الجداول، ويعيد `pnpm db:migrate` إنشاء أي جدول مفقود عند توفر `DATABASE_URL`. لا يحذف الأمر البيانات الموجودة. خادم `server/api.mjs` ما زال يستخدم SQLite ولم يتصل بهذه الجداول بعد.

يحتوي `vercel-web` على نسخة الويب المجمعة من Flutter. يحدد `vercel.json` مجلد النشر، ويؤكد أمر البناء وجود ملفات البداية. اربط المشروع بمستودع SOCIAL واختر جذر المستودع وفرع `main` في Vercel، ثم أعد النشر. إذا كانت هناك إعدادات بناء يدوية متعارضة، أزلها أو اجعل مجلد الإخراج `vercel-web`.

بعد تعديل واجهة Flutter، أعد بناء الويب ثم حدّث الملفات المجمعة قبل حفظ التغيير في Git:

```powershell
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run -O2 --dart-define=DEMO=false
Copy-Item build/web/* vercel-web -Recurse -Force
```

نسخة Vercel الحالية تعرض الواجهة فقط. الخادم في `server/api.mjs` يحتاج عملية Node مستمرة وقاعدة بيانات دائمة. لن يعمل تسجيل الهاتف أو إدارة الشركات أو الربط من النشر الثابت وحده. بعد توفير عنوان خادم API يعمل، أعد بناء الويب باستخدام `--dart-define=API_URL=https://your-api.example` مع الخيارات السابقة، ثم حدّث `vercel-web` وانشر مجددًا. تشغيل الواجهة والخادم على نطاقين مختلفين يحتاج دعم الاتصال بينهما في الخادم.
