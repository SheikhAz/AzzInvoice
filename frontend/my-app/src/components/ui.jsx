import { createContext, useCallback, useContext, useEffect, useId, useRef, useState } from 'react'

const P = {
  home: 'M4 11l8-7 8 7M6 10v9h12v-9',
  file: 'M7 3h7l4 4v14H7zM14 3v4h4M10 12h5M10 16h5',
  users: 'M9 11a3 3 0 100-6 3 3 0 000 6zM3 20c0-3 3-5 6-5s6 2 6 5M16 5.5a3 3 0 010 5.5M18 15c2 .6 3 2.300 3 5',
  box: 'M4 8l8-4 8 4v8l-8 4-8-4zM4 8l8 4 8-4M12 12v8',
  gear: 'M12 15a3 3 0 100-6 3 3 0 000 6zM19 12l2-1-1-3-2 .5-1.500-1.500.5-2-3-1-1 2h-2l-1-2-3 1 .5 2L6 8.500 4 8l-1 3 2 1v2l-2 1 1 3 2-.5L7.500 19l-.5 2 3 1 1-2h2l1 2 3-1-.5-2 1.500-1.500 2 .5 1-3-2-1z',
  plus: 'M12 5v14M5 12h14',
  search: 'M11 18a7 7 0 100-14 7 7 0 000 14zM20 20l-4-4',
  chevron: 'M6 9l6 6 6-6',
  check: 'M5 12.500l4.500 4.500L19 7',
  cloud: 'M7 18a4 4 0 01-.5-7.900A6 6 0 0118 9.500 4 4 0 0117 18z',
  cloudoff: 'M3 3l18 18M7 18a4 4 0 01-.5-7.900M9.500 5.500A6 6 0 0118 9.500a4 4 0 012 6.800M10 18h7',
  share: 'M12 4v11M8 8l4-4 4 4M5 14v6h14v-6',
  download: 'M12 4v11M8 11l4 4 4-4M5 20h14',
  printer: 'M7 9V3h10v6M7 17H4v-7h16v7h-3M7 14h10v7H7z',
  trash: 'M4 7h16M10 7V4h4v3M6 7l1 13h10l1-13M10 11v6M14 11v6',
  copy: 'M9 9h11v11H9zM5 15V4h11',
  edit: 'M4 20h4L19 9l-4-4L4 16zM13 7l4 4',
  x: 'M6 6l12 12M18 6L6 18',
  refresh: 'M20 12a8 8 0 11-2.500-5.800M20 4v5h-5',
  alert: 'M12 4l9 16H3zM12 10v4M12 17v.5',
  back: 'M15 5l-7 7 7 7',
  more: 'M5 12h.01M12 12h.01M19 12h.01',
  logout: 'M10 4H5v16h5M15 8l4 4-4 4M19 12H9',
  upload: 'M12 16V5M8 9l4-4 4 4M5 20h14',
}
export function Icon({ name, size = 20 }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true" focusable="false">
      <path d={P[name]} />
    </svg>
  )
}

export function Button({ variant = 'card', icon, children, className = '', type = 'button', ...rest }) {
  return (
    <button type={type} className={`btn btn--${variant} ${className}`} {...rest}>
      {icon && <Icon name={icon} size={18} />}
      {children}
    </button>
  )
}

export function Field({ label, error, hint, children, className = '', ...input }) {
  const id = useId()
  const el = children
    ? (typeof children === 'function' ? children({ id, 'aria-invalid': !!error || undefined, 'aria-describedby': `${id}-m` }) : children)
    : <input id={id} className="input" aria-invalid={!!error || undefined} aria-describedby={`${id}-m`} {...input} />
  return (
    <div className={`field ${className}`}>
      <label htmlFor={id} className="field__label">{label}</label>
      {el}
      <p id={`${id}-m`} className={`field__msg${error ? ' field__msg--err' : ''}`} role={error ? 'alert' : undefined}>{error || hint || ''}</p>
    </div>
  )
}

export const Select = ({ options, ...rest }) => (
  <select className="input" {...rest}>
    {options.map((o) => (typeof o === 'object' ? <option key={o.value} value={o.value}>{o.label}</option> : <option key={o}>{o}</option>))}
  </select>
)

export function Segmented({ label, value, onChange, options, className = '', showLabel = false }) {
  const refs = useRef([])
  const onKey = (e, i) => {
    const d = e.key === 'ArrowRight' || e.key === 'ArrowDown' ? 1 : e.key === 'ArrowLeft' || e.key === 'ArrowUp' ? -1 : 0
    if (!d) return
    e.preventDefault()
    const n = (i + d + options.length) % options.length
    onChange(options[n].value); refs.current[n]?.focus()
  }
  return (
    <div className={`segwrap ${className}`}>
    {showLabel && <span className="field__label">{label}</span>}
    <div className="seg" role="radiogroup" aria-label={label}>
      {options.map((o, i) => (
        <button key={o.value} ref={(el) => (refs.current[i] = el)} type="button" role="radio" aria-checked={value === o.value} tabIndex={value === o.value ? 0 : -1}
          className={`seg__opt${value === o.value ? ' is-on' : ''}`} onClick={() => onChange(o.value)} onKeyDown={(e) => onKey(e, i)}>
          {o.label}
        </button>
      ))}
    </div>
    </div>
  )
}

export const Tag = ({ children, tone }) => <span className={`tag${tone ? ` tag--${tone}` : ''}`}>{children}</span>

export function Skeleton({ rows = 4 }) {
  return (
    <div className="skel" role="status" aria-label="Loading">
      {Array.from({ length: rows }, (_, i) => <span key={i} className="skel__row" style={{ '--w': `${92 - i * 11}%` }} />)}
    </div>
  )
}

export function Empty({ title, children, action }) {
  return (
    <div className="empty">
      <h3>{title}</h3>
      {children && <p>{children}</p>}
      {action}
    </div>
  )
}

export function ErrorBox({ title = 'Something broke', children, action }) {
  return (
    <div className="errorbox" role="alert">
      <Icon name="alert" />
      <div><h3>{title}</h3><p>{children}</p>{action}</div>
    </div>
  )
}

/* Toasts: only for undo and for results the screen does not already show. */
const ToastCtx = createContext(() => {})
export const useToast = () => useContext(ToastCtx)
export function ToastProvider({ children }) {
  const [t, setT] = useState(null)
  const timer = useRef()
  const show = useCallback((msg, action) => {
    clearTimeout(timer.current)
    setT({ msg, action, k: Date.now() })
    timer.current = setTimeout(() => setT(null), action ? 7000 : 3500)
  }, [])
  return (
    <ToastCtx.Provider value={show}>
      {children}
      <div className="toast-area" aria-live="polite">
        {t && (
          <div className="toast" key={t.k}>
            <span>{t.msg}</span>
            {t.action && <button type="button" className="toast__btn" onClick={() => { t.action.run(); setT(null) }}>{t.action.label}</button>}
          </div>
        )}
      </div>
    </ToastCtx.Provider>
  )
}

export function Menu({ label, items, align = 'end' }) {
  const [open, setOpen] = useState(false)
  const ref = useRef(null)
  useEffect(() => {
    if (!open) return
    const off = (e) => { if (!ref.current?.contains(e.target)) setOpen(false) }
    const esc = (e) => { if (e.key === 'Escape') { setOpen(false); ref.current?.querySelector('button')?.focus() } }
    document.addEventListener('pointerdown', off); document.addEventListener('keydown', esc)
    return () => { document.removeEventListener('pointerdown', off); document.removeEventListener('keydown', esc) }
  }, [open])
  return (
    <div className="menu" ref={ref}>
      <button type="button" className="btn btn--bare btn--icon" aria-label={label} aria-haspopup="menu" aria-expanded={open} onClick={() => setOpen((o) => !o)}><Icon name="more" /></button>
      {open && (
        <div className={`menu__list menu__list--${align}`} role="menu">
          {items.map((it) => (
            <button key={it.label} type="button" role="menuitem" className="menu__item" onClick={() => { setOpen(false); it.run() }}>
              <Icon name={it.icon} size={16} />{it.label}
            </button>
          ))}
        </div>
      )}
    </div>
  )
}

export function useOnline() {
  const [on, setOn] = useState(typeof navigator === 'undefined' ? true : navigator.onLine)
  useEffect(() => {
    const u = () => setOn(true), d = () => setOn(false)
    window.addEventListener('online', u); window.addEventListener('offline', d)
    return () => { window.removeEventListener('online', u); window.removeEventListener('offline', d) }
  }, [])
  return on
}

export function PageHead({ title, back, children }) {
  return (
    <div className="pagehead">
      <div className="pagehead__t">
        {back && <a href={`#${back}`} className="btn btn--bare btn--icon" aria-label="Back"><Icon name="back" /></a>}
        <h1>{title}</h1>
      </div>
      {children && <div className="pagehead__a">{children}</div>}
    </div>
  )
}


/* Tap-to-pick pills that wrap onto new lines instead of scrolling sideways. */
export function Choice({ label, value, onChange, options, className = '' }) {
  const refs = useRef([])
  const onKey = (e, i) => {
    const d = e.key === 'ArrowRight' || e.key === 'ArrowDown' ? 1 : e.key === 'ArrowLeft' || e.key === 'ArrowUp' ? -1 : 0
    if (!d) return
    e.preventDefault()
    const n = (i + d + options.length) % options.length
    onChange(options[n].value); refs.current[n]?.focus()
  }
  const sel = options.findIndex((o) => String(o.value) === String(value))
  return (
    <div className={`choicewrap ${className}`}>
      <span className="field__label">{label}</span>
      <div className="choice" role="radiogroup" aria-label={label}>
        {options.map((o, i) => (
          <button key={o.value} ref={(el) => (refs.current[i] = el)} type="button" role="radio" aria-checked={i === sel}
            tabIndex={i === sel || (sel < 0 && i === 0) ? 0 : -1} className="choice__b" onClick={() => onChange(o.value)} onKeyDown={(e) => onKey(e, i)}>
            {o.label}
          </button>
        ))}
      </div>
    </div>
  )
}