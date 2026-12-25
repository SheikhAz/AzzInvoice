import { useEffect } from 'react'
import { StoreProvider, useStore } from './store'
import { ToastProvider, ErrorBox, Button } from './components/ui'
import { Shell } from './components/Shell'
import { useRoute, go, A } from './lib/router'
import { Onboarding, Auth, Setup } from './screens/Entry'
import { Home } from './screens/Home'
import { Landing } from './screens/Landing'
import { BillNew } from './screens/BillNew'
import { QuickBill } from './screens/QuickBill'
import { Preview } from './screens/Preview'
import { Invoices } from './screens/Invoices'
import { Customers, CustomerDetail } from './screens/Customers'
import { Products } from './screens/Products'
import { Settings } from './screens/Settings'

function Pressed() {
  // Filter for the pressed "Paid" ink: a shade wall offset into the letterforms, broken up by noise.
  return (
    <svg width="0" height="0" className="defs" aria-hidden="true" focusable="false">
      <filter id="press" x="-10%" y="-10%" width="120%" height="120%">
        <feTurbulence type="fractalNoise" baseFrequency="0.9" numOctaves="2" seed="7" result="n" />
        <feColorMatrix in="n" type="matrix" values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0 0 0 1.6 -0.35" result="mask" />
        <feComposite in="SourceGraphic" in2="mask" operator="in" result="ink" />
        <feOffset in="SourceAlpha" dx="-0.8" dy="-1" result="wall" />
        <feFlood floodColor="currentColor" floodOpacity="0.35" />
        <feComposite in2="wall" operator="in" result="shade" />
        <feMerge><feMergeNode in="shade" /><feMergeNode in="ink" /></feMerge>
      </filter>
    </svg>
  )
}

function Routes() {
  const { state, business } = useStore()
  const { path, query } = useRoute()
  const loading = state.status === 'loading'

  useEffect(() => {
    if (loading) return
    const open = ['/login', '/signup']
    if (path === '/about' || (path === '/' && !state.signedIn)) return // public pages
    if (!state.onboarded && !state.signedIn) { if (path !== '/welcome') go('/welcome', { replace: true }); return }
    if (!state.signedIn) { if (!open.includes(path)) go(state.account ? '/login' : '/signup', { replace: true }); return }
    if (!business && path !== '/setup') { go('/setup', { replace: true }); return }
    if (business && (open.includes(path) || path === '/welcome' || path === '/setup')) go('/', { replace: true })
  }, [loading, state.onboarded, state.signedIn, state.account, business, path])

  if (loading) return <Onboarding loading />
  if (state.status === 'error' && !state.signedIn) return <div className="wrap auth"><ErrorBox title="Saved data could not be read" action={<Button onClick={() => { localStorage.removeItem('rangbill.v1'); location.reload() }}>Start fresh</Button>}>The browser would not return what was saved.</ErrorBox></div>
  if (path === '/about') return <Landing section="about" />
  if (path === '/' && !state.signedIn) return <Landing />
  if (!state.onboarded && !state.signedIn) return <Onboarding />
  if (!state.signedIn) return <Auth mode={path === '/signup' ? 'signup' : 'login'} />
  if (!business) return <Setup />

  let view
  const seg = path.split('/').filter(Boolean)
  if (path === '/') view = <Home />
  else if (path === '/bill/new') view = <BillNew key={query.edit || query.copy || query.customer || 'new'} />
  else if (path === '/bill/quick') view = <QuickBill key={business.id} />
  else if (seg[0] === 'invoice' && seg[1]) view = <Preview id={seg[1]} key={seg[1]} />
  else if (seg[0] === 'invoices') view = <Invoices />
  else if (seg[0] === 'customers' && seg[1]) view = <CustomerDetail id={seg[1]} key={seg[1]} />
  else if (seg[0] === 'customers') view = <Customers />
  else if (seg[0] === 'products') view = <Products />
  else if (seg[0] === 'settings') view = <Settings />
  else view = <Home />
  return <Shell path={path}>{view}<p className="aboutlink"><A to="/about">About AzzInvoice and its developer</A></p></Shell>
}

export default function App() {
  return (
    <StoreProvider>
      <ToastProvider>
        <Pressed />
        <Routes />
      </ToastProvider>
    </StoreProvider>
  )
}
