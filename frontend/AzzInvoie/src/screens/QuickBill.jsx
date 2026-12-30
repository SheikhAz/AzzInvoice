import { useMemo, useState } from 'react'
import { useStore, buildInvoice, nextNumber } from '../store'
import { go, setQuery, useRoute } from '../lib/router'
import { Button, Choice, Field, Icon, PageHead, Segmented, Select, useToast } from '../components/ui'
import { GstinLookup } from '../components/GstinLookup'
import { InvoiceSheet } from '../components/InvoiceSheet'
import { PaymentDate } from '../components/PaymentDate'
import { calcInvoice, checkGstin, inr, rateOf, slabOptions, num, STATE_LIST, paymentsFor, todayISO, uid, UNITS } from '../lib/gst'
import { matchProduct, resolveCustomer, resolveItems } from '../lib/quick'

const blankCustomer = () => ({ id: '', legalName: '', tradeName: '', gstin: '', address: '', stateCode: '', phone: '' })
const blankRow = () => ({ key: uid('ln'), productId: '', name: '', rate: '', qty: '1', unit: 'Piece', pack: '', hsn: '', gst: '' })
const MODES = ['Cash', 'UPI', 'Bank', 'Cheque']
const SHOWN = 6
const STEPS = ['Billing and customer', 'Products', 'Preview']
const dec = (s) => s.replace(/[^0-9.]/g, '')
const has = (q, values) => values.some((v) => String(v || '').toLowerCase().includes(q.trim().toLowerCase()))
const focusError = () => requestAnimationFrame(() => document.querySelector('[aria-invalid="true"]')?.focus())

/** One-page bill: customer and products are typed here and saved to their sections when the bill is generated. */
export function QuickBill() {
  const { data, business, dispatch } = useStore()
  const { query } = useRoute()
  const toast = useToast()
  const [draft, setDraft] = useState(() => ({
    mode: business.nonGst ? 'simple' : 'gst', date: todayISO(), customer: blankCustomer(), rows: [blankRow()],
    payStatus: 'pending', paidAmt: '', payMode: 'Cash', payDate: '', gstStatus: '',
  }))
  const [err, setErr] = useState({})
  const [saving, setSaving] = useState(false)
  const set = (p) => setDraft((d) => ({ ...d, ...p }))
  const gst = draft.mode === 'gst'
  const taxed = !business.nonGst
  const number = nextNumber(business)
  // A non-GST bill starts with the shop's own state.
  const customer = { ...draft.customer, gstin: gst ? draft.customer.gstin : '', stateCode: draft.customer.stateCode || (gst ? '' : business.stateCode) }
  const filled = draft.rows.filter((r) => r.name.trim() || r.rate)

  const customerErrors = () => {
    const er = {}
    if (gst && !checkGstin(draft.customer.gstin).ok) er.gstin = 'A GST bill needs a valid GSTIN'
    if (!draft.customer.legalName.trim()) er.legalName = 'Enter the customer\u2019s name'
    if (gst && !draft.customer.stateCode) er.stateCode = 'Choose the state, it decides CGST+SGST or IGST'
    return er
  }
  const itemErrors = () => {
    if (!filled.length) return { items: 'Add at least one product' }
    if (filled.some((r) => !r.name.trim() || !(num(r.rate) > 0) || !(num(r.qty) > 0))) return { items: 'Every product needs a name, a price and a quantity above zero' }
    return {}
  }

  // The step lives in the URL so the back button works; a reload or a cleared field falls back to the first unfinished step.
  const wanted = Number(query.step) || 1
  const step = wanted > 1 && Object.keys(customerErrors()).length ? 1 : wanted > 2 && Object.keys(itemErrors()).length ? 2 : Math.min(wanted, 3)
  const goStep = (n) => { setQuery({ step: n === 1 ? '' : String(n) }); window.scrollTo(0, 0) }

  const calc = calcInvoice({ items: filled, mode: draft.mode, bizState: business.stateCode, custState: customer.stateCode, registered: taxed })
  const preview = { number, date: draft.date, mode: draft.mode, customer, vehicle: '', calc, payments: [], items: filled }

  const next = (e) => {
    e.preventDefault()
    const er = step === 1 ? customerErrors() : itemErrors()
    setErr(er)
    if (Object.keys(er).length) return focusError()
    goStep(step + 1)
  }

  const generate = () => {
    if (draft.payStatus === 'partial' && !(num(draft.paidAmt) > 0 && num(draft.paidAmt) < calc.grand)) {
      setErr({ paid: `Enter an amount below ${inr(calc.grand)}` }); return focusError()
    }
    setSaving(true)
    const stored = resolveCustomer({ ...draft.customer, gstin: gst ? draft.customer.gstin : '', gstStatus: gst ? draft.gstStatus : '' }, data.customers)
    if (!stored.stateCode) stored.stateCode = business.stateCode
    const { items, products } = resolveItems(filled, data.products, draft.mode, taxed)
    // The bill keeps a GSTIN only when it is a GST bill, even if the saved customer has one.
    const billed = gst ? stored : { ...stored, gstin: '' }
    const amount = draft.payStatus === 'paid' ? calc.grand : draft.payStatus === 'partial' ? num(draft.paidAmt) : 0
    const inv = buildInvoice({ biz: business, number, customer: billed, draft: { date: draft.date, mode: draft.mode, vehicle: '', items, payments: paymentsFor({ amount, date: draft.payDate || todayISO(), mode: draft.payMode }) } })
    dispatch({ type: 'saveInvoice', invoice: inv, customer: stored, bump: true })
    // Reversed because new products go to the top of the list.
    for (const product of [...products].reverse()) dispatch({ type: 'saveProduct', product })
    toast(`${inv.number} created. Customer and products saved.`)
    go(`/invoice/${inv.id}`)
  }

  return (
    <>
      <PageHead title="Quick bill" back="/" />
      <ol className="steps quickbill__steps" aria-label="Progress">
        {STEPS.map((s, i) => <li key={s}><span aria-current={step === i + 1 ? 'step' : undefined}>{i + 1} {s}</span></li>)}
      </ol>

      {step === 1 && (
        <form className="pform quickbill" onSubmit={next} noValidate>
          <CustomerSection draft={draft} set={set} err={err} setErr={setErr} business={business} customers={data.customers} number={number} />
          <div className="quickbill__foot"><Button type="submit" variant="ink">Next: add products</Button></div>
        </form>
      )}

      {step === 2 && (
        <form className="pform quickbill" onSubmit={next} noValidate>
          <ProductSection draft={draft} set={set} err={err} setErr={setErr} products={data.products} calc={calc} filled={filled} taxed={taxed} />
          <div className="quickbill__foot">
            <p className="modal__total"><span>Total</span><strong className="fig">&#8377;{inr(calc.grand)}</strong></p>
            <Button onClick={() => goStep(1)}>Back</Button>
            <Button type="submit" variant="ink">Next: preview</Button>
          </div>
        </form>
      )}

      {step === 3 && (
        <div className="pform quickbill">
          <div className="sheetwrap"><InvoiceSheet inv={preview} biz={business} paper={business.paper || 'a4'} live /></div>
          <section className="pform__sec" aria-labelledby="qp">
            <h3 id="qp">Payment</h3>
            <Choice label="Status" value={draft.payStatus} onChange={(v) => set({ payStatus: v, payDate: '' })} options={[{ value: 'paid', label: 'Paid' }, { value: 'partial', label: 'Partial' }, { value: 'pending', label: 'On credit' }]} />
            {draft.payStatus === 'partial' && (
              <Field label="Amount paid" error={err.paid}>
                {(a) => <div className="money"><span aria-hidden="true">&#8377;</span><input {...a} className="input input--money fig" inputMode="decimal" autoComplete="off" value={draft.paidAmt} onChange={(e) => { set({ paidAmt: dec(e.target.value) }); setErr({}) }} /></div>}
              </Field>
            )}
            {draft.payStatus !== 'pending' && <Choice label="Paid by" value={draft.payMode} onChange={(v) => set({ payMode: v })} options={MODES.map((m) => ({ value: m, label: m }))} />}
            {draft.payStatus !== 'pending' && <PaymentDate value={draft.payDate} onChange={(v) => set({ payDate: v })} />}
          </section>
          <p className="muted pform__tip">Generating the bill also saves this customer and these products. A changed price replaces the saved one.</p>
          <div className="quickbill__foot">
            <Button onClick={() => goStep(2)}>Back</Button>
            <Button variant="ink" onClick={generate} disabled={saving}>Generate bill</Button>
          </div>
        </div>
      )}
    </>
  )
}

function CustomerSection({ draft, set, err, setErr, business, customers, number }) {
  const [q, setQ] = useState('')
  const gst = draft.mode === 'gst'
  const c = draft.customer
  const setCust = (p) => set({ customer: { ...c, ...p } })
  const hits = useMemo(() => customers.filter((x) => !q || has(q, [x.legalName, x.tradeName, x.phone, x.gstin])), [customers, q])
  const pick = (x) => { set({ customer: { ...blankCustomer(), ...x }, gstStatus: x.gstStatus || '' }); setErr({}); setQ('') }

  // A saved GSTIN fills everything at once; changing away from a picked customer starts clean.
  const onGstin = (v) => {
    setErr({ ...err, gstin: '' })
    const known = v.length === 15 && customers.find((x) => x.gstin === v)
    if (known) return pick(known)
    if (c.id) return set({ customer: { ...blankCustomer(), gstin: v }, gstStatus: '' })
    set({ customer: { ...c, gstin: v }, gstStatus: '' })
  }
  const onResult = (r) => {
    set({ customer: { ...c, stateCode: r.stateCode, legalName: r.legalName || c.legalName, tradeName: r.tradeName || c.tradeName, address: r.address || c.address }, gstStatus: r.status || '' })
    setErr({})
  }

  return (
    <>
      <section className="pform__sec" aria-labelledby="q1">
        <h3 id="q1"><span className="pform__n">1</span>Billing type</h3>
        {business.nonGst
          ? <p className="muted">Non-GST bill. Your shop is set up without GST.</p>
          : <Segmented showLabel label="Bill type" value={draft.mode} onChange={(v) => { set({ mode: v }); setErr({}) }} options={[{ value: 'gst', label: 'GST billing' }, { value: 'simple', label: 'Non-GST billing' }]} />}
        <div className="pform__two">
          <div className="field"><span className="field__label">Invoice number</span><p className="billno fig">{number}</p></div>
          <Field label="Date" type="date" value={draft.date} onChange={(e) => set({ date: e.target.value })} />
        </div>
      </section>

      <section className="pform__sec" aria-labelledby="q2">
        <h3 id="q2"><span className="pform__n">2</span>Customer details</h3>
        {customers.length > 0 && (
          <div className="field">
            <label className="field__label" htmlFor="q-cust">Saved customers ({customers.length})</label>
            <div className="search"><Icon name="search" size={18} /><input id="q-cust" className="input" type="search" autoComplete="off" placeholder="Search by name, phone or GSTIN" value={q} onChange={(e) => setQ(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') e.preventDefault() }} /></div>
            <ul className="picker__list picker__list--flow quickbill__saved" aria-label="Saved customers">
              {hits.length ? hits.slice(0, q ? 20 : SHOWN).map((x) => (
                <li key={x.id}><button type="button" className="picker__opt" aria-pressed={c.id === x.id} onClick={() => pick(x)}>
                  <span>{x.tradeName || x.legalName}{c.id === x.id && <span className="muted"> (selected)</span>}</span><span className="fig muted">{x.gstin || x.phone}</span>
                </button></li>
              )) : <li className="picker__none">No saved customer matches. Type the details below.</li>}
            </ul>
          </div>
        )}
        {gst && (
          <>
            <GstinLookup label="Customer GSTIN" value={c.gstin} status={draft.gstStatus} onChange={onGstin} onResult={onResult} />
            {err.gstin && <p className="field__msg field__msg--err" role="alert">{err.gstin}</p>}
          </>
        )}
        <Field label={gst ? 'Legal name' : 'Customer name'} autoComplete="off" value={c.legalName} onChange={(e) => setCust({ legalName: e.target.value })} error={err.legalName} />
        <div className="pform__two">
          {gst && <Field label="Trade name (optional)" autoComplete="off" value={c.tradeName} onChange={(e) => setCust({ tradeName: e.target.value })} />}
          <Field label="Phone (optional)">{(a) => <div className="money"><span aria-hidden="true">+91</span><input {...a} className="input input--phone fig" type="tel" inputMode="numeric" autoComplete="off" value={c.phone} onChange={(e) => setCust({ phone: e.target.value.replace(/\D/g, '').slice(0, 10) })} /></div>}</Field>
        </div>
        {!business.nonGst && (
          <Field label="State" error={err.stateCode} hint={gst ? 'Filled from the GSTIN. It decides CGST + SGST or IGST' : 'It decides CGST + SGST or IGST'}>
            {(a) => <Select {...a} value={c.stateCode || (gst ? '' : business.stateCode)} onChange={(e) => setCust({ stateCode: e.target.value })} options={[{ value: '', label: 'Choose state' }, ...STATE_LIST.map((s) => ({ value: s.code, label: `${s.code} ${s.name}` }))]} />}
          </Field>
        )}
        <Field label="Address (optional)">{(a) => <textarea {...a} className="input input--area" rows="2" value={c.address} onChange={(e) => setCust({ address: e.target.value })} />}</Field>
      </section>
    </>
  )
}

function ProductSection({ draft, set, err, setErr, products, calc, filled, taxed }) {
  const [q, setQ] = useState('')
  const gst = draft.mode === 'gst'
  const { rows } = draft
  const hits = products.filter((p) => !q || has(q, [p.name, p.brand, p.hsn, p.shade]))
  const update = (next) => { set({ rows: next }); setErr({}) }
  const upd = (key, patch) => update(rows.map((r) => (r.key === key ? { ...r, ...patch } : r)))
  const fromSaved = (p) => ({ productId: p.id, name: p.name, rate: String(p.price), unit: p.unit, pack: p.pack || '', hsn: p.hsn || '', gst: p.gst ?? '' })
  const add = (p) => {
    const empty = rows.find((r) => !r.name.trim() && !r.rate)
    if (empty) upd(empty.key, fromSaved(p))
    else update([...rows, { ...blankRow(), ...fromSaved(p) }])
    setQ('')
  }
  // Typing the full name of a saved product fills the rest of the row.
  const rename = (row, name) => {
    const known = products.filter((p) => p.name.trim().toLowerCase() === name.trim().toLowerCase())
    upd(row.key, known.length === 1 ? { ...fromSaved(known[0]), name } : { name, productId: '', pack: '' })
  }
  const remove = (key) => update(rows.length > 1 ? rows.filter((r) => r.key !== key) : [blankRow()])

  return (
    <>
      {products.length > 0 && (
        <section className="pform__sec" aria-labelledby="q3">
          <h3 id="q3">Saved products ({products.length})</h3>
          <div className="search"><Icon name="search" size={18} /><input className="input" type="search" autoComplete="off" aria-label="Search saved products" placeholder="Name, brand, HSN or shade" value={q} onChange={(e) => setQ(e.target.value)} onKeyDown={(e) => { if (e.key === 'Enter') e.preventDefault() }} /></div>
          <ul className="picker__list picker__list--flow quickbill__saved" aria-label="Saved products">
            {hits.length ? hits.slice(0, q ? 20 : SHOWN).map((p) => (
              <li key={p.id}><button type="button" className="picker__opt" aria-label={`Add ${p.name} ${p.pack ? `${p.pack} ${p.unit}` : p.unit}`} onClick={() => add(p)}>
                <span>{p.name}<span className="muted"> {p.pack ? `${p.pack} ${p.unit}` : p.unit}</span></span><span className="picker__add fig">&#8377;{inr(p.price)}<Icon name="plus" size={16} /></span>
              </button></li>
            )) : <li className="picker__none">No saved product matches. Type it below.</li>}
          </ul>
        </section>
      )}

      <section className="pform__sec" aria-labelledby="q4">
        <h3 id="q4">Products on this bill</h3>
        <ul className="lines">
          {rows.map((r, i) => {
            const n = i + 1
            const line = calc.lines[filled.indexOf(r)]
            const isNew = r.name.trim() && !matchProduct(r, products)
            return (
              <li className="line" key={r.key}>
                <div className="line__top">
                  <span className="line__name">Product {n}{isNew && <span className="line__sub">New, will be saved</span>}</span>
                  <Button variant="bare" icon="x" className="btn--icon" aria-label={`Remove product ${n}`} onClick={() => remove(r.key)} />
                </div>
                <Field label="Product name" autoComplete="off" value={r.name} error={err.items && !r.name.trim() ? 'Enter the product name' : ''} onChange={(e) => rename(r, e.target.value)} />
                <div className="line__grid">
                  <label className="field"><span className="field__label">{taxed ? 'Price before GST' : 'Price'}</span><span className="money"><span aria-hidden="true">&#8377;</span><input className="input input--cell input--rs fig" aria-label={`Price, product ${n}`} aria-invalid={(!!err.items && !(num(r.rate) > 0)) || undefined} inputMode="decimal" value={r.rate} onChange={(e) => upd(r.key, { rate: dec(e.target.value) })} /></span></label>
                  <label className="field"><span className="field__label">Quantity</span><input className="input input--cell fig" aria-label={`Quantity, product ${n}`} aria-invalid={(!!err.items && !(num(r.qty) > 0)) || undefined} inputMode="decimal" value={r.qty} onChange={(e) => upd(r.key, { qty: dec(e.target.value) })} /></label>
                  <label className="field"><span className="field__label">Unit</span><Select aria-label={`Unit, product ${n}`} value={r.unit} disabled={!!r.productId} onChange={(e) => upd(r.key, { unit: e.target.value })} options={UNITS} /></label>
                  {taxed && <label className="field"><span className="field__label">GST %</span><Select aria-label={`GST percent, product ${n}`} value={String(rateOf(r, draft.mode))} onChange={(e) => upd(r.key, { gst: Number(e.target.value) })} options={slabOptions(rateOf(r, draft.mode))} /></label>}
                  {taxed && <label className="field"><span className="field__label">HSN (optional)</span><input className="input input--cell fig" aria-label={`HSN, product ${n}`} inputMode="numeric" value={r.hsn} onChange={(e) => upd(r.key, { hsn: e.target.value.replace(/\D/g, '').slice(0, 8) })} /></label>}
                </div>
                <p className="line__amt"><span>{line?.tax > 0 ? 'Line total with GST' : 'Line total'}</span><span className="fig">&#8377;{inr(line?.amount || 0)}</span></p>
              </li>
            )
          })}
        </ul>
        {err.items && <p className="field__msg field__msg--err" role="alert">{err.items}</p>}
        <Button icon="plus" onClick={() => update([...rows, blankRow()])}>Add another product</Button>
      </section>
    </>
  )
}
