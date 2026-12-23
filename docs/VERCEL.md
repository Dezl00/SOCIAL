# نشر واجهة نسق على Vercel

يحتوي `vercel-web` على نسخة الويب المجمعة من Flutter. يحدد `vercel.json` مجلد النشر، ويؤكد أمر البناء وجود ملفات البداية. اربط المشروع بمستودع SOCIAL واختر جذر المستودع وفرع `main` في Vercel، ثم أعد النشر. إذا كانت هناك إعدادات بناء يدوية متعارضة، أزلها أو اجعل مجلد الإخراج `vercel-web`.

بعد تعديل واجهة Flutter، أعد بناء الويب ثم حدّث الملفات المجمعة قبل حفظ التغيير في Git:

```powershell
flutter build web --release --no-web-resources-cdn --no-wasm-dry-run -O2 --dart-define=DEMO=false
Copy-Item build/web/* vercel-web -Recurse -Force
```

نسخة Vercel الحالية تعرض الواجهة فقط. الخادم في `server/api.mjs` يحتاج عملية Node مستمرة وقاعدة بيانات دائمة. لن يعمل تسجيل الهاتف أو إدارة الشركات أو الربط من النشر الثابت وحده. بعد توفير عنوان خادم API يعمل، أعد بناء الويب باستخدام `--dart-define=API_URL=https://your-api.example` مع الخيارات السابقة، ثم حدّث `vercel-web` وانشر مجددًا. تشغيل الواجهة والخادم على نطاقين مختلفين يحتاج دعم الاتصال بينهما في الخادم.
