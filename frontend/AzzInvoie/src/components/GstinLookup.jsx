import { useState } from 'react'
import { Button, Field, Icon, Tag } from './ui'
import { checkGstin, cleanGstin, STATES } from '../lib/gst'
import { lookupGstin } from '../lib/services'

/** GSTIN input with a fetch button, loading state, status badge and warning banner. */
export function GstinLookup({ value, onChange, onResult, label = 'GSTIN', status, name = 'gstin' }) {
  const [busy, setBusy] = useState(false)
  const [err, setErr] = useState('')
  const [note, setNote] = useState('')
  const check = checkGstin(value)
  const showErr = value.length >= 15 && !check.ok ? check.msg : ''

  const run = async () => {
    setErr(''); setNote(''); setBusy(true)
    const r = await lookupGstin(value)
    setBusy(false)
    if (!r.ok) { setErr(r.error); return }
    onResult?.(r)
    if (!r.connected) setNote(`GSTIN is valid. State ${r.stateCode}, ${r.stateName}, filled in. Name and address are not looked up yet, so type them in.`)
  }

  return (
    <div className="gstin">
      <div className="gstin__row">
        <Field label={label} name={name} value={value} autoComplete="off" autoCapitalize="characters" spellCheck="false" inputMode="text" maxLength={15}
          className="gstin__field" placeholder="15 characters" error={err || showErr} hint={check.ok ? `State ${check.stateCode}, ${STATES[check.stateCode]}` : check.reason === 'short' ? check.msg : ''}
          onChange={(e) => { setErr(''); setNote(''); onChange(cleanGstin(e.target.value)) }} />
        <Button variant="card" icon={busy ? undefined : 'refresh'} onClick={run} disabled={busy || !check.ok} aria-busy={busy} className="gstin__btn">
          {busy ? <span className="spin" aria-hidden="true" /> : null}{busy ? 'Fetching' : 'Fetch details'}
        </Button>
      </div>
      {note && <p className="gstin__note">{note}</p>}
      {status && status !== 'Active' && (
        <div className="banner banner--warn" role="alert"><Icon name="alert" size={18} /><p>This GSTIN shows as <strong>{status}</strong>. Input tax credit may not be available to your customer on this bill.</p></div>
      )}
      {status === 'Active' && <Tag tone="ok">GSTIN active</Tag>}
    </div>
  )
}
