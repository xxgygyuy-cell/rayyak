import {Link,NavLink,Outlet} from 'react-router-dom'
import {Menu,Search,UserRound,LogOut,ShieldCheck} from 'lucide-react'
import {useState} from 'react'
import {brand} from '../../config/brand'
import {useAuth} from '../../features/auth/auth-context'
import {supabase} from '../../lib/supabase'
export function Shell(){
 const {user,profile,mfaVerified}=useAuth();const [menu,setMenu]=useState(false)
 const nav=[['/','الرئيسية'],['/search','اكتشف'],['/posts','المقالات']]
 return <div className="app-shell">
  <header className="topbar">
   <div className="topbar-inner">
    <Link to="/" className="brand" aria-label={brand.nameAr}><span className="brand-mark">ر</span><span><b>{brand.nameAr}</b><small>{brand.tagline}</small></span></Link>
    <nav className="desktop-nav" aria-label="القائمة الرئيسية">{nav.map(([to,label])=><NavLink key={to} to={to} end={to==='/'}>{label}</NavLink>)}</nav>
    <div className="top-actions">
     <Link className="icon-button" to="/search" aria-label="بحث"><Search size={19}/></Link>
     {user?<><Link className="icon-button" to="/profile"><UserRound size={19}/></Link>{profile?.role==='admin'&&mfaVerified&&<Link className="admin-link" to="/admin"><ShieldCheck size={16}/> الإدارة</Link>}<button className="icon-button" aria-label="تسجيل الخروج" onClick={()=>void supabase?.auth.signOut()}><LogOut size={18}/></button></>:<Link className="button button-small" to="/login">دخول / حساب جديد</Link>}
     <button className="icon-button mobile-menu" onClick={()=>setMenu(v=>!v)} aria-label="فتح القائمة"><Menu/></button>
    </div>
   </div>
   {menu&&<nav className="mobile-nav">{nav.map(([to,label])=><NavLink key={to} to={to} onClick={()=>setMenu(false)}>{label}</NavLink>)}</nav>}
  </header>
  <main><Outlet/></main>
  <footer className="footer"><div className="container footer-inner"><div><b>{brand.nameAr}</b><p>رأي الناس اللي اشترت فعلاً.</p></div><div className="footer-links"><Link to="/privacy">الخصوصية</Link><Link to="/terms">الشروط</Link><Link to="/contact">تواصل معنا</Link></div><small>© {new Date().getFullYear()} {brand.nameAr}</small></div></footer>
 </div>
}
