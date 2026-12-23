# رأيّك — المرحلة الثانية: واجهة الموقع والمصادقة

## ما تم بناؤه
- تطبيق Vite + React + TypeScript مع HashRouter.
- واجهة عربية RTL وهوية ورقية بخط Reem Kufi وIBM Plex Sans Arabic.
- الصفحة الرئيسية تقرأ الفئات والمنتجات والمنشورات من Supabase دون بيانات تجريبية.
- بحث عن المنتجات.
- تسجيل/دخول بالبريد وكلمة المرور، تأكيد البريد، استعادة كلمة المرور، وGoogle OAuth.
- جلسات Supabase مستمرة مع Auth state listener.
- صفحات أساسية وروابط قانونية أولية.
- إدارة الاستعلامات عبر TanStack Query والتحقق عبر Zod وReact Hook Form.

## التشغيل المحلي
1. ثبّت Node.js 20 أو أحدث.
2. انسخ `.env.example` إلى `.env`.
3. ضع عنوان مشروع Supabase ومفتاح anon/publishable في `.env`.
4. نفّذ `npm install`.
5. نفّذ `npm run dev`.

## إعداد Supabase Auth
- من Authentication > URL Configuration أضف رابط الموقع المحلي `http://localhost:5173` ضمن Site URL/Redirect URLs.
- أضف رابط GitHub Pages بعد النشر ضمن Redirect URLs.
- فعّل Email provider وEmail confirmation.
- فعّل Google provider وأدخل OAuth Client ID وClient Secret في لوحة Supabase؛ لا تضع Google Client Secret في ملفات الواجهة.
- راجع Google OAuth authorized redirect URI في لوحة Google Cloud حسب القيمة التي يعرضها Supabase.

## ملاحظات مهمة
- لا يوجد مفتاح service_role في الواجهة.
- لا يتم إنشاء بيانات منتجات وهمية. لو الجداول فارغة ستظهر حالات فارغة.
- لوحة الإدارة في هذه المرحلة مجرد مدخل أولي؛ فرض MFA والتحقق النهائي من AAL2 وربط كل عمليات الإدارة سيتم في مرحلة الإدارة، ولا تعتبر هذه الصفحة وحدها حدًا أمنيًا.
- النصوص القانونية المعروضة مسودات وليست استشارة قانونية.
- GitHub Pages لا يشغّل Backend؛ Supabase هو الـ Backend.
