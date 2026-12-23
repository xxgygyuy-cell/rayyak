# رأيّك | Rayyak

منصة عربية لمراجعات المنتجات والمتاجر مبنية حول تجارب شراء حقيقية، مع طلبات توثيق شراء خاصة، تقييمات، مقارنة، متابعة أسعار، ومحتوى إداري.

> هذا المستودع يحتوي تطبيق الواجهة وملفات قاعدة البيانات. تشغيل نسخة إنتاجية يتطلب مشروع Supabase حقيقيًا وإضافة مفاتيح البيئة وإعدادات المصادقة والنشر كما هو موضح أدناه.

## التقنية

- React + TypeScript + Vite
- Tailwind CSS، React Router باستخدام HashRouter، TanStack Query
- Supabase Auth / Postgres / Storage / RLS / RPC / Edge Functions
- GitHub Pages للنشر الثابت

## التشغيل المحلي

المتطلبات: Node.js 22 أو أحدث، npm، ومشروع Supabase.

```bash
npm install
cp .env.example .env.local
npm run dev
```

املأ `VITE_SUPABASE_URL` و`VITE_SUPABASE_ANON_KEY` في `.env.local`. لا تضع `service_role` أو أي سر إداري في متغير يبدأ بـ `VITE_` أو داخل الواجهة.

## إعداد Supabase

1. أنشئ مشروع Supabase.
2. طبّق ملفات `supabase/migrations/001_...sql` حتى `007_...sql` بالترتيب، باستخدام Supabase CLI أو SQL Editor.
3. راجع `supabase/seed_admin.sql` محليًا، وتأكد أن البريد المدرج هو بريد المالك الصحيح، ثم نفّذه يدويًا داخل SQL Editor. الملف مستثنى من Git عمدًا.
4. فعّل تأكيد البريد الإلكتروني، واضبط Google OAuth فقط إذا كنت ستستخدمه.
5. فعّل MFA/TOTP في إعدادات Auth، ثم سجّل عامل المصادقة لحساب الإدارة وتحقق منه. لوحة الإدارة تتطلب AAL2.
6. راجع إعدادات Auth: عناوين الموقع وإعادة التوجيه، حدود الإرسال، وسياسات كلمات المرور.
7. انشر دالة حذف الفواتير:

```bash
supabase functions deploy cleanup-invoice
```

تستخدم الدالة متغيرات Supabase القياسية داخل بيئة Edge Function، وتتحقق من جلسة المستخدم و`is_admin()` قبل حذف ملف من `purchase-invoices`. لا تضف `SUPABASE_SERVICE_ROLE_KEY` إلى الواجهة أو GitHub Pages.
8. شغّل استعلامات `supabase/tests/release_smoke.sql` من SQL Editor وتحقق من النتائج.

## إعداد GitHub Pages

1. ارفع المشروع إلى مستودع GitHub على الفرع `main`.
2. من **Settings → Secrets and variables → Actions** أضف:
   - `VITE_SUPABASE_URL`
   - `VITE_SUPABASE_ANON_KEY` (المفتاح العام publishable/anon فقط)
3. من **Settings → Pages → Build and deployment** اختر **GitHub Actions**.
4. ادفع commit إلى `main` أو شغّل workflow يدويًا من تبويب Actions.
5. انتظر نجاح مهمتي Build وDeploy، ثم افتح رابط Pages الظاهر في بيئة `github-pages`.

تم ضبط Vite على مسارات نسبية، ويستخدم التطبيق HashRouter لتفادي أخطاء إعادة التوجيه في GitHub Pages.

## الأوامر

```bash
npm run dev       # تشغيل محلي
npm run typecheck # فحص TypeScript
npm run build     # بناء نسخة النشر داخل dist
npm run preview   # معاينة نسخة البناء محليًا
```

## الملفات الحساسة

- `.env.local` وملفات `.env.*` مستثناة من Git.
- `supabase/seed_admin.sql` مستثنى من Git.
- لا تستخدم مفتاح `service_role` في تطبيق المتصفح مطلقًا.
- لا تمنح حسابًا دور admin من الواجهة؛ مصدر الصلاحية هو allowlist وقواعد قاعدة البيانات.

## ما يحتاج إعدادًا خاصًا قبل الإطلاق

- إعداد مشروع Supabase الفعلي ومفاتيحه.
- إدخال بريد المالك في allowlist عبر ملف seed المحلي.
- تفعيل MFA وOAuth وإعداد روابط إعادة التوجيه.
- نشر Edge Function واختبار حذف الفاتورة على بيانات تجريبية.
- مراجعة النصوص القانونية وسياسة الخصوصية والاحتفاظ بالفواتير.
- تنفيذ اختبار قبول يدوي على حساب مستخدم عادي وحساب إدارة، بما في ذلك منع الوصول غير المصرح به.

## الحالة الحالية — 23 ديسمبر 2026

- تم ربط المشروع الفعلي في Supabase وتطبيق migrations من `001` إلى `007` بالترتيب.
- قاعدة البيانات تحتوي 34 جدولًا عامًا، وجميعها مفعّل عليها RLS.
- تم إنشاء 10 فئات أساسية، وتجهيز bucket الفواتير `purchase-invoices` كمساحة خاصة غير عامة.
- تم نشر Edge Function `cleanup-invoice` وهي نشطة مع فرض JWT والتحقق من صلاحية الإدارة وAAL2.
- تم ضبط قائمة السماح لحساب مالك المشروع؛ يجب إنشاء الحساب بالبريد المدرج في `supabase/seed_admin.sql` وتأكيده حتى يُمنح دور الإدارة تلقائيًا.
- تم توحيد اسم bucket الفواتير في الواجهة والدالة واختبار الإصدار على `purchase-invoices` بدل الاسم القديم غير المتطابق.
- لم يتم نشر الواجهة على عنوان عام بعد. لا يوجد مستودع GitHub متصل حتى الآن.
- لم يكتمل `npm install` في بيئة البناء الحالية بسبب تعذر الوصول إلى npm registry (DNS `EAI_AGAIN`)، لذلك لم يتم تأكيد `npm run build` بعد.
- إعداد MFA/TOTP لحساب الإدارة مطلوب قبل استخدام لوحة الإدارة؛ لا يتم تجاوز شرط AAL2.

لا تعتبر هذه النسخة منشورة أو جاهزة للإنتاج قبل نجاح بناء الواجهة، ربط مستودع النشر، وإتمام اختبار تسجيل الحساب والمراجعات ورفع الفواتير وصلاحيات الإدارة.
