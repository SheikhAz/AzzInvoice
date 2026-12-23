import { useEffect, useRef } from 'react'
import { Icon } from './ui'

/** Glass dialog: a bottom sheet on phones, a centred panel on larger screens. */
/** Leave out onClose for a dialog that must be completed. A new sheenKey replays the shine. */
export function Modal({ title, onClose, children, footer, wide = false, sheenKey }) {
  const panel = useRef(null)
  useEffect(() => {
    const prev = document.activeElement
    const scrollY = window.scrollY
    document.body.style.overflow = 'hidden'
    panel.current?.querySelector('[data-autofocus]')?.focus()
    const key = (e) => {
      if (e.key === 'Escape') { e.preventDefault(); onClose?.(); return }
      if (e.key !== 'Tab') return
      const f = [...panel.current.querySelectorAll('button, input, select, textarea, [tabindex]:not([tabindex="-1"])')].filter((x) => !x.disabled && x.offsetParent !== null)
      if (!f.length) return
      const first = f[0], last = f[f.length - 1]
      if (e.shiftKey && document.activeElement === first) { e.preventDefault(); last.focus() }
      else if (!e.shiftKey && document.activeElement === last) { e.preventDefault(); first.focus() }
    }
    document.addEventListener('keydown', key)
    return () => { document.removeEventListener('keydown', key); document.body.style.overflow = ''; window.scrollTo(0, scrollY); prev?.focus?.() }
  }, [onClose])
  return (
    <div className="modal">
      <div className="modal__scrim" onClick={onClose} />
      <div className={`modal__panel${wide ? ' modal__panel--wide' : ''}`} role="dialog" aria-modal="true" aria-labelledby="modal-title" ref={panel}>
        <span key={sheenKey} className="modal__sheen" aria-hidden="true" />
        <header className="modal__head">
          <span className="modal__grab" aria-hidden="true" />
          <h2 id="modal-title">{title}</h2>
          {onClose && <button type="button" className="btn btn--bare btn--icon" aria-label="Close" onClick={onClose}><Icon name="x" /></button>}
        </header>
        <div className="modal__body">{children}</div>
        {footer && <footer className="modal__foot">{footer}</footer>}
      </div>
    </div>
  )
}
