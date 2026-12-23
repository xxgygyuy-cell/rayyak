import React from 'react'
import ReactDOM from 'react-dom/client'
import {RouterProvider} from 'react-router-dom'
import {QueryClientProvider} from '@tanstack/react-query'
import {AuthProvider} from './features/auth/auth-context'
import {router} from './app/router'
import {queryClient} from './lib/query-client'
import './styles.css'
ReactDOM.createRoot(document.getElementById('root')!).render(
 <React.StrictMode><QueryClientProvider client={queryClient}><AuthProvider><RouterProvider router={router}/></AuthProvider></QueryClientProvider></React.StrictMode>
)
