import { Choice, Field } from './ui'
import { fmtDate, todayISO } from '../lib/gst'

/** When the money was received. `value` is yyyy-mm-dd, or empty for today. */
export function PaymentDate({ value, onChange }) {
  const today = todayISO()
  return (
    <>
      <Choice label="Payment date" value={value ? 'custom' : 'today'} onChange={(v) => onChange(v === 'custom' ? value || today : '')}
        options={[{ value: 'today', label: `Today, ${fmtDate(today)}` }, { value: 'custom', label: 'Custom date' }]} />
      {value && <Field label="Paid on" type="date" name="paidOn" max={today} value={value} onChange={(e) => onChange(e.target.value)} />}
    </>
  )
}
