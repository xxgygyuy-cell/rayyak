# رأيّك — المرحلة الخامسة: النشر والتسليم

## ما تمت إضافته
- GitHub Actions لبناء المشروع ونشر مجلد `dist` على GitHub Pages.
- استخدام مسارات Vite نسبية لتجنب ربط البناء باسم مستودع ثابت.
- ملف `supabase/config.toml` وإعداد Edge Function.
- Edge Function باسم `cleanup-invoice`: تتحقق من JWT ثم من `is_admin()` (والتي تشترط AAL2)، ولا تحذف إلا فاتورة طلب تحقق سبق اتخاذ قرار بشأنه.
- استعلامات فحص إصدار في `supabase/tests/release_smoke.sql`.
- دليل تشغيل وتسليم عربي في `README.md`.

## إعداد النشر
1. أضف `VITE_SUPABASE_URL` و`VITE_SUPABASE_ANON_KEY` كـ GitHub Actions secrets.
2. اختر GitHub Actions كمصدر GitHub Pages.
3. طبّق migrations من 001 إلى 007، ثم seed الإدارة محليًا يدويًا.
4. فعّل MFA/TOTP لحساب الإدارة.
5. انشر `cleanup-invoice` باستخدام Supabase CLI.

## حدود هذا التسليم
- لا توجد بيانات دخول أو مفاتيح مشروع Supabase حقيقية داخل الملفات.
- لم يتم إنشاء مستودع GitHub أو نشر الموقع نيابة عن المالك؛ ذلك يتطلب صلاحية على حسابه.
- تعذر تأكيد `npm run build` في بيئة العمل لأن تثبيت حزم npm لم يكتمل؛ يجب انتظار نتيجة GitHub Actions أو تشغيل `npm install` ثم `npm run build` محليًا.
- Edge Function مضافة للمشروع لكن لا تعمل على Supabase قبل نشرها.
