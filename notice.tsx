import {AlertCircle,CheckCircle2,Info} from 'lucide-react'
import type {ReactNode} from 'react'
export function Notice({kind='info',children}:{kind?:'info'|'error'|'success';children:ReactNode}) {
 const Icon=kind==='error'?AlertCircle:kind==='success'?CheckCircle2:Info
 return <div role="status" className={`notice notice-${kind}`}><Icon size={18}/><span>{children}</span></div>
}
