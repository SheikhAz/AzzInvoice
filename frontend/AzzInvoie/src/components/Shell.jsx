import { useEffect, useRef, useState } from 'react'
import { Icon, useOnline } from './ui'
import { useStore } from '../store'
import { go } from '../lib/router'

const TABS = [
  { to: '/', label: 'Home', icon: 'home', match: (p) => p === '/' },
  { to: '/invoices', label: 'Invoices', icon: 'file', match: (p) => p.startsWith('/invoices') || p.startsWith('/invoice/') },
  { to: '/customers', label: 'Customers', icon: 'users', match: (p) => p.startsWith('/customers') },
  { to: '/products', label: 'Products', icon: 'box', match: (p) => p.startsWith('/products') },
  { to: '/settings', label: 'Settings', icon: 'gear', match: (p) => p.startsWith('/settings') },
]

function BusinessSwitcher() {
  const { state, business, dispatch } = useStore()
  const [open, setOpen] = useState(false)
  const ref = useRef(null)
  useEffect(() => {
    if (!open) return
    const off = (e) => { if (!ref.current?.contains(e.target)) setOpen(false) }
    const esc = (e) => { if (e.key === 'Escape') setOpen(false) }
    document.addEventListener('pointerdown', off); document.addEventListener('keydown', esc)
    return () => { document.removeEventListener('pointerdown', off); document.removeEventListener('keydown', esc) }
  }, [open])
  return (
    <div className="switcher" ref={ref}>
      <button type="button" className="switcher__btn" aria-haspopup="listbox" aria-expanded={open} onClick={() => setOpen((o) => !o)}>
        <span className="switcher__name">{business?.name}</span><Icon name="chevron" size={16} />
      </button>
      {open && (
        <div className="menu__list menu__list--start" role="listbox" aria-label="Switch business">
          {state.businesses.map((b) => (
            <button key={b.id} type="button" role="option" aria-selected={b.id === business?.id} className="menu__item" onClick={() => { dispatch({ type: 'switchBiz', id: b.id }); setOpen(false); go('/') }}>
              {b.id === business?.id ? <Icon name="check" size={16} /> : <span className="menu__gap" />}{b.name}
            </button>
          ))}
          <button type="button" className="menu__item menu__item--add" onClick={() => { setOpen(false); go('/settings?add=1') }}><Icon name="plus" size={16} />Add another business</button>
        </div>
      )}
    </div>
  )
}

export function Shell({ path, children }) {
  const online = useOnline()
  return (
    <>
      <header className="topbar">
        <div className="topbar__in wrap">
          <BusinessSwitcher />
          <nav className="topnav" aria-label="Main">
            {TABS.map((t) => <a key={t.to} href={t.to} className="topnav__a" aria-current={t.match(path) ? 'page' : undefined}>{t.label}</a>)}
          </nav>
          <p className="syncstat" role="status">
            <Icon name={online ? 'cloud' : 'cloudoff'} size={18} />
            <SyncText online={online} />
          </p>
        </div>
      </header>
      <main className="main wrap" id="main">{children}</main>
      <nav className="tabbar" aria-label="Main">
        {TABS.map((t) => (
          <a key={t.to} href={t.to} className="tabbar__a" aria-current={t.match(path) ? 'page' : undefined}>
            <Icon name={t.icon} size={22} /><span>{t.label}</span>
          </a>
        ))}
      </nav>
    </>
  )
}

function SyncText({ online }) {
  const { syncInfo, syncNow } = useStore()
  if (!online) return <span>Offline, saving on this device</span>
  if (syncInfo.error) return <button type="button" className="linkbtn" title={syncInfo.error} onClick={syncNow}>Not synced: {syncInfo.error} Tap to retry</button>
  return <span>{syncInfo.at ? 'Synced to your account' : 'Saved on this device'}</span>
}
