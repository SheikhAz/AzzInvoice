import { useMemo, useState } from 'react'
import { useStore, useCustomerDue } from '../store'
import { A, go, setQuery, useRoute } from '../lib/router'
import { Button, Empty, Field, PageHead, Select, Skeleton, useToast, Icon, Tag,Segmented } from '../components/ui'
import { GstinLookup } from '../components/GstinLookup'
import { InvoiceTable } from '../components/InvoiceTable'
import { checkGstin, dueOf as billDue, inr, STATE_LIST, STATES, todayISO, uid, num } from '../lib/gst'
import { Modal } from '../components/Modal'
import { isMine } from '../lib/device'

const blank = () => ({ id: uid('cus'), legalName: '', tradeName: '', gstin: '', address: '', stateCode: '', phone: '' })

export function CustomerDialog({ initial, isNew, onSave, onClose }) {
  const [c, setC] = useState(initial)
  const [err, setErr] = useState({})
  const [status, setStatus] = useState(initial.gstStatus)
  const set = (p) => setC((x) => ({ ...x, ...p }))
  const submit = (e) => {
    e.preventDefault()
    const er = {}
    if (!c.legalName.trim()) er.legalName = 'Enter the legal name'
    if (c.gstin && !checkGstin(c.gstin).ok) er.gstin = 'This GSTIN is not valid'
    if (!c.stateCode) er.stateCode = 'Choose the state, it decides CGST+SGST or IGST'
    setErr(er)
    if (Object.keys(er).length) { requestAnimationFrame(() => document.querySelector('.modal [aria-invalid="true"]')?.focus()); return }
    onSave({ ...c, legalName: c.legalName.trim(), gstStatus: status })
  }
  return (
    <Modal title={isNew ? 'Add a customer' : 'Edit customer'} onClose={onClose}
      footer={<><Button onClick={onClose}>Cancel</Button><Button type="submit" variant="ink" form="customer-form">{isNew ? 'Save customer' : 'Save changes'}</Button></>}>
      <form id="customer-form" className="pform" onSubmit={submit} noValidate>
        <section className="pform__sec" aria-labelledby="cf1">
          <h3 id="cf1"><span className="pform__n">1</span>Start with the GSTIN</h3>
          <GstinLookup value={c.gstin} status={status} onChange={(v) => set({ gstin: v })}
            onResult={(r) => { set({ stateCode: r.stateCode, ...(r.legalName ? { legalName: r.legalName } : {}), ...(r.tradeName ? { tradeName: r.tradeName } : {}), ...(r.address ? { address: r.address } : {}) }); if (r.status) setStatus(r.status) }} />
          <p className="muted pform__tip">No GSTIN? Leave it empty and fill the rest.</p>
        </section>

        <section className="pform__sec" aria-labelledby="cf2">
          <h3 id="cf2"><span className="pform__n">2</span>Who is it?</h3>
          <Field label="Legal name" name="legal" autoComplete="off" data-autofocus={isNew && !c.gstin ? '' : undefined} value={c.legalName} onChange={(e) => set({ legalName: e.target.value })} error={err.legalName} />
          <Field label="Trade name (optional)" name="trade" autoComplete="off" value={c.tradeName} onChange={(e) => set({ tradeName: e.target.value })} hint="The name you call the shop" />
          <Field label="Phone" hint="Used to send bills on WhatsApp">
            {(a) => <div className="money"><span aria-hidden="true">+91</span><input {...a} className="input input--phone fig" name="tel" type="tel" inputMode="numeric" autoComplete="off" value={c.phone} onChange={(e) => set({ phone: e.target.value.replace(/\D/g, '').slice(0, 10) })} /></div>}
          </Field>
        </section>

        <section className="pform__sec" aria-labelledby="cf3">
          <h3 id="cf3"><span className="pform__n">3</span>Where is it?</h3>
          <Field label="State" error={err.stateCode} hint={c.stateCode ? 'Filled from the GSTIN, change it if needed' : 'It decides CGST + SGST or IGST'}>
            {(a) => <Select {...a} name="state" value={c.stateCode} onChange={(e) => set({ stateCode: e.target.value })} options={[{ value: '', label: 'Choose state' }, ...STATE_LIST.map((s) => ({ value: s.code, label: `${s.code} ${s.name}` }))]} />}
          </Field>
          <Field label="Address (optional)">{(a) => <textarea {...a} className="input input--area" rows="2" name="address" value={c.address} onChange={(e) => set({ address: e.target.value })} />}</Field>
        </section>
      </form>
    </Modal>
  )
}

export function Customers() {
  const { state, data, dispatch } = useStore()
  const { query } = useRoute()
  const dueOf = useCustomerDue()
  const toast = useToast()
  const q = (query.q || '').toLowerCase()
  const onlyDue = query.due === '1'
  const adding = query.add === '1'

  const rows = useMemo(() => data.customers
    .map((c) => ({ ...c, due: dueOf(c.id) }))
    .filter((c) => (!onlyDue || c.due > 0) && (!q || [c.legalName, c.tradeName, c.phone, c.gstin].some((v) => (v || '').toLowerCase().includes(q))))
    .sort((a, b) => b.due - a.due || a.legalName.localeCompare(b.legalName)), [data.customers, q, onlyDue, dueOf])
  const totalDue = rows.reduce((a, c) => a + c.due, 0)

  const del = (c) => {
    dispatch({ type: 'deleteCustomer', id: c.id })
    toast(`Removed ${c.legalName}. Their past bills stay.`, { label: 'Undo', run: () => dispatch({ type: 'restoreCustomer', customer: c }) })
  }

  return (
    <>
      <PageHead title={onlyDue ? 'Pending ledger' : 'Customers'}><Button variant="ink" icon="plus" onClick={() => setQuery({ add: '1' })}>Add customer</Button></PageHead>
      {adding && <CustomerDialog isNew initial={blank()} onClose={() => setQuery({ add: '' })} onSave={(customer) => { dispatch({ type: 'saveCustomer', customer }); setQuery({ add: '' }) }} />}
      <div className="toolbar">
        <div className="search"><Icon name="search" size={18} /><input className="input" type="search" name="q" aria-label="Search customers" placeholder="Name, phone or GSTIN" value={query.q || ''} onChange={(e) => setQuery({ q: e.target.value })} /></div>
        <Segmented label="Show" value={onlyDue ? 'due' : 'all'} onChange={(v) => setQuery({ due: v === 'due' ? '1' : '' })} options={[{ value: 'all', label: 'All customers' }, { value: 'due', label: 'Pending dues' }]} />
      </div>
      {onlyDue && rows.length > 0 && <p className="duesum">Total pending <span className="fig">&#8377;{inr(totalDue)}</span></p>}
      {state.status === 'loading' ? <Skeleton rows={5} />
        : data.customers.length === 0 ? <Empty title="No customers saved" action={<Button variant="ink" icon="plus" onClick={() => setQuery({ add: '1' })}>Add a customer</Button>}>Save your distributors once. Their GSTIN, address and state fill into every new bill.</Empty>
        : rows.length === 0 ? <Empty title={onlyDue ? 'Nobody owes you anything' : 'No match'}>{onlyDue ? 'Every saved customer is settled.' : 'Try another name, phone or GSTIN.'}</Empty>
        : (
          <table className="tbl tbl--stack tbl--customers">
            <thead><tr><th scope="col">Customer</th><th scope="col">GSTIN</th><th scope="col">Phone</th><th scope="col" className="r">Pending due</th></tr></thead>
            <tbody>
              {rows.map((c) => (
                <tr key={c.id}>
                  <td data-label="Customer" className="tbl__main"><A to={`/customers/${c.id}`} className="tbl__link">{c.tradeName || c.legalName}</A>{c.tradeName && <span className="tbl__sub">{c.legalName}</span>}</td>
                    <td data-label="GSTIN" className="fig c-gstin">{c.gstin || 'None'}</td>
                    <td data-label="Phone" className="fig c-phone">{c.phone}</td>
                    <td data-label="Pending due" className={`r fig tbl__amt ${c.due > 0 ? 'c-due' : 'c-clear'}`}>{c.due > 0 ? inr(c.due) : '0.00'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
    </>
  )
}

export function CustomerDetail({ id }) {
  const { data, dispatch } = useStore()
  const toast = useToast()
  const dueOf = useCustomerDue()
  const c = data.customers.find((x) => x.id === id)
  const [editing, setEditing] = useState(false)
  const [amt, setAmt] = useState('')
  const [mode, setMode] = useState('Cash')
  const [err, setErr] = useState('')
  const [busy, setBusy] = useState(false)
  if (!c) return <Empty title="Customer not found" action={<Button onClick={() => go('/customers')}>Back to customers</Button>}>They may have been removed.</Empty>
  const bills = data.invoices.filter((i) => i.customer.id === c.id)
  const due = dueOf(c.id)
  // Payments can be recorded only against bills made on this device.
  const payable = Math.round(bills.filter(isMine).reduce((a, i) => a + billDue(i), 0) * 100) / 100

  const pay = (e) => {
    e.preventDefault()
    const n = num(amt)
    if (n <= 0) return setErr('Enter the amount received')
    if (n > payable) return setErr(`That is more than the ₹${inr(payable)} due on bills made on this device`)
    dispatch({ type: 'recordPayment', customerId: c.id, amount: n, mode, date: todayISO() })
    setAmt(''); setErr(''); toast(`Recorded \u20B9${inr(n)} from ${c.tradeName || c.legalName}`)
  }
  const refresh = async () => {
    setBusy(true)
    const { lookupGstin } = await import('../lib/services')
    const r = await lookupGstin(c.gstin)
    setBusy(false)
    if (!r.ok) return toast(r.error)
    if (!r.connected) return toast('GSTIN is valid. Live status needs the GST lookup connected.')
    dispatch({ type: 'saveCustomer', customer: { ...c, gstStatus: r.status || c.gstStatus } }); toast(`Status: ${r.status || 'unknown'}`)
  }

  return (
    <>
      <PageHead title={c.tradeName || c.legalName} back="/customers"><Button variant="ink" icon="plus" onClick={() => go(`/bill/new?customer=${c.id}`)}>New bill</Button></PageHead>
      {editing && <CustomerDialog initial={c} onClose={() => setEditing(false)} onSave={(customer) => { dispatch({ type: 'saveCustomer', customer }); setEditing(false) }} />}
        <section className="stock profile">
          <dl className="dl">
            <div><dt>Legal name</dt><dd>{c.legalName}</dd></div>
            <div><dt>GSTIN</dt><dd className="fig num--info">{c.gstin || 'None'} {c.gstStatus && <Tag tone={c.gstStatus === 'Active' ? 'ok' : undefined}>{c.gstStatus}</Tag>}</dd></div>
            <div><dt>State</dt><dd>{c.stateCode ? `${c.stateCode}, ${STATES[c.stateCode]}` : 'Not set'}</dd></div>
            <div><dt>Phone</dt><dd className="fig num--wait">{c.phone || 'None'}</dd></div>
            <div className="dl__wide"><dt>Address</dt><dd>{c.address || 'None'}</dd></div>
          </dl>
          <div className="profile__acts">
            <Button icon="edit" onClick={() => setEditing(true)}>Edit</Button>
            {c.gstin && <Button icon="refresh" disabled={busy} aria-busy={busy} onClick={refresh}>{busy ? 'Checking' : 'Refresh GST status'}</Button>}
            <Button icon="trash" onClick={() => { del(); }} className="btn--quiet" aria-label="Remove customer">Remove</Button>
          </div>
        </section>

      <section className="block" aria-labelledby="ledger">
        <div className="block__head"><h2 id="ledger">Credit ledger</h2><p className="duesum">Pending <span className="fig">&#8377;{inr(due)}</span></p></div>
        {payable > 0 ? (
          <form className="payform" onSubmit={pay} noValidate>
            <Field label="Amount received" name="amount" inputMode="decimal" autoComplete="off" value={amt} onChange={(e) => { setAmt(e.target.value.replace(/[^0-9.]/g, '')); setErr('') }} error={err} />
            <Field label="Mode">{(p) => <Select {...p} value={mode} onChange={(e) => setMode(e.target.value)} options={['Cash', 'UPI', 'Bank', 'Cheque']} />}</Field>
            <Button type="submit" variant="ink">Record payment</Button>
          </form>
        ) : <p className="muted">{due > 0 ? 'These bills were made on another device. Record the payment there.' : bills.length ? 'All settled.' : 'No bills for this customer yet.'}</p>}
        {bills.length > 0 && <InvoiceTable invoices={bills} showCustomer={false} />}
      </section>
    </>
  )

  function del() {
    dispatch({ type: 'deleteCustomer', id: c.id })
    toast(`Removed ${c.legalName}`, { label: 'Undo', run: () => dispatch({ type: 'restoreCustomer', customer: c }) })
    go('/customers')
  }
}
