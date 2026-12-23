# رأيّك | Rayyak

منصة عربية لمراجعات المنتجات والمتاجر مبنية حول تجارب شراء حقيقية، مع طلبات توثيق شراء خاصة، تقييمات، مقارنة، متابعة أسعار، ومحتوى إداري.

## التقنية
- React + TypeScript + Vite
- Tailwind CSS، React Router باستخدام HashRouter، TanStack Query
- Supabase Auth / Postgres / Storage / RLS / RPC / Edge Functions
- GitHub Pages للنشر الثابت

## التشغيل
المتطلبات: Node.js 22 أو أحدث، npm، ومشروع Supabase.

```bash
npm install
cp .env.example .env.local
npm run dev
```

أضف `VITE_SUPABASE_URL` و`VITE_SUPABASE_ANON_KEY` إلى `.env.local`. لا تضع `service_role` أو أي سر إداري في متغير يبدأ بـ `VITE_` أو داخل الواجهة.

## Supabase
1. طبّق migrations من `001` إلى `007` بالترتيب.
2. راجع ملف `supabase/seed_admin.sql` محليًا ونفّذه يدويًا بعد التأكد من بريد المالك. هذا الملف مستثنى من Git عمدًا.
3. فعّل تأكيد البريد الإلكتروني وMFA/TOTP لحساب الإدارة.
4. انشر Edge Function بالأمر `supabase functions deploy cleanup-invoice`.
5. نفّذ اختبارات `supabase/tests/release_smoke.sql`.

## GitHub Pages
يوجد workflow في `.github/workflows/deploy.yml` للنشر عند كل push إلى `main`. يلزم إضافة GitHub Actions secrets التالية:
- `VITE_SUPABASE_URL`
- `VITE_SUPABASE_ANON_KEY` (المفتاح العام publishable/anon فقط)

ثم اختيار GitHub Actions من إعدادات Pages. لا تضع مفتاح `service_role` في GitHub Pages أو في الواجهة.

## الأمان
- ملفات `.env.*` مستثناة من Git باستثناء `.env.example`.
- `supabase/seed_admin.sql` مستثنى من Git.
- لا تستخدم مفتاح `service_role` في تطبيق المتصفح.
- لا تمنح دور admin من الواجهة؛ مصدر الصلاحية هو allowlist وقواعد قاعدة البيانات.

## الحالة — 23 ديسمبر 2026
- مشروع Supabase المرتبط يحتوي على 34 جدولًا عامًا، وجميعها مفعّل عليها RLS.
- تم تجهيز 10 فئات أساسية وbucket خاص باسم `purchase-invoices`.
- Edge Function `cleanup-invoice` منشورة ونشطة مع فرض JWT.
- حساب المالك لم يظهر بعد ضمن `auth.users` عند آخر فحص؛ يلزم إنشاء الحساب وتأكيد البريد حتى يتم تفعيل صلاحيات الإدارة.
- لم يتم تأكيد نجاح بناء الواجهة محليًا؛ محاولة تثبيت حزم npm انتهت بمهلة اتصال. سيجري التحقق من نتيجة GitHub Actions بعد رفع الملفات.
- لا تعتبر النسخة جاهزة للإنتاج قبل نجاح البناء، ضبط أسرار النشر، وتأكيد اختبار تسجيل الدخول والمراجعات والفواتير وصلاحيات الإدارة.
