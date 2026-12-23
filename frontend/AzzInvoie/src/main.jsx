import { StrictMode } from 'react'
import { createRoot } from 'react-dom/client'
import './app.css'
import { applyTheme, watchSystemTheme } from './lib/theme'
applyTheme(); watchSystemTheme()
import App from './App.jsx'

if (import.meta.env.VITE_DEMO) { const { seedDemo } = await import('./lib/demoSeed'); if (!localStorage.getItem('rangbill.v1')) seedDemo() }

createRoot(document.getElementById('root')).render(<StrictMode><App /></StrictMode>)
