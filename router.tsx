import {createHashRouter,Navigate} from 'react-router-dom'
import type {ReactNode} from 'react'
import {Shell} from '../components/layout/shell'
import {HomePage} from '../features/home/home-page'
import {AuthPage} from '../features/auth/auth-pages'
import {ProfilePage,SearchPage,SimplePage} from './pages'
import {useAuth} from '../features/auth/auth-context'
import {ProductDetail} from '../features/products/product-detail'
import {StoreDetail} from '../features/stores/store-detail'
import {ReviewForm} from '../features/reviews/review-form'
import {ComparePage} from '../features/products/compare-page'
import {AfterSixMonthSurvey} from '../features/reviews/after-six-month'
import {AdminPage} from '../features/admin/admin-page'
import {PostsPage,PostDetailPage} from '../features/admin/posts-page'
function Protected({children}:{children:ReactNode}){const {user,loading}=useAuth();if(loading)return <div className="container page">جارٍ التحقق من الجلسة...</div>;return user?children:<Navigate to="/login" replace/>}
export const router=createHashRouter([{element:<Shell/>,children:[
 {path:'/',element:<HomePage/>},{path:'/search',element:<SearchPage/>},{path:'/products/:id',element:<ProductDetail/>},
 {path:'/stores/:id',element:<StoreDetail/>},
 {path:'/write-review/:id',element:<Protected><ReviewForm/></Protected>},
 {path:'/reviews/:id/after-six-months',element:<Protected><AfterSixMonthSurvey/></Protected>},
 {path:'/compare',element:<ComparePage/>},
 {path:'/login',element:<AuthPage mode="login"/>},{path:'/signup',element:<AuthPage mode="signup"/>},{path:'/forgot-password',element:<AuthPage mode="reset"/>},{path:'/reset-password',element:<AuthPage mode="new-password"/>},
 {path:'/profile',element:<Protected><ProfilePage/></Protected>},{path:'/admin',element:<Protected><AdminPage/></Protected>},
 {path:'/posts',element:<PostsPage/>},{path:'/posts/:slug',element:<PostDetailPage/>},
 {path:'/privacy',element:<SimplePage title="سياسة الخصوصية" body="مسودة سياسة الخصوصية: نجمع الحد الأدنى من البيانات اللازمة لتشغيل الحساب والمراجعات، ونستخدم صلاحيات قاعدة البيانات لحماية بياناتك. سيتم اعتماد النص القانوني النهائي قبل الإطلاق."/>},
 {path:'/terms',element:<SimplePage title="الشروط والأحكام" body="مسودة الشروط: يجب أن تعكس المراجعات تجربة شراء حقيقية، ويُمنع التلاعب بالتقييمات أو نشر محتوى مضلل أو مسيء. النص النهائي يحتاج مراجعة قانونية قبل الإطلاق."/>},
 {path:'/contact',element:<SimplePage title="تواصل معنا" body="قناة التواصل ونموذج الرسائل سيتم تفعيلهما ضمن ميزات المجتمع والإدارة."/>},
 {path:'*',element:<SimplePage title="الصفحة غير موجودة" body="الرابط غير صحيح أو الصفحة لم تُنشأ بعد."/>}
]}])
