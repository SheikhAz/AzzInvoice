import { useMemo, useState } from 'react'
import { useStore, buildInvoice, nextNumber } from '../store'
import { go, setQuery, useRoute } from '../lib/router'
import { Button, Choice, Field, Icon, Segmented, Select, useToast } from '../components/ui'
import { Modal } from '../components/Modal'
import { GstinLookup } from '../components/GstinLookup'
import { InvoiceSheet } from '../components/InvoiceSheet'
import { PaymentDate } from '../components/PaymentDate'
import { calcInvoice, checkGstin, fmtDate, inr, rateOf, slabOptions, num, STATE_LIST, STATES, paymentsFor, todayISO, uid } from '../lib/gst'
import { isMine } from '../lib/device'

const blankCustomer = () => ({ id: '', legalName: '', tradeName: '', gstin: '', address: '', stateCode: '', phone: '' })
const MODES = ['Cash', 'UPI', 'Bank', 'Cheque']

function initialDraft({ query, data, business }) {
  const base = { mode: business.nonGst ? 'simple' : 'gst', date: todayISO(), vehicle: '', customer: blankCustomer(), items: [], payStatus: 'pending', paidAmt: '', payMode: 'Cash', payDate: '', gstStatus: '' }
  const src = data.invoices.find((i) => i.id === (query.edit || query.copy) && isMine(i))
  if (src) {
    const paid = src.payments.reduce((a, p) => a + p.amount, 0)
    return {
      ...base, mode: src.mode, vehicle: src.vehicle || '', customer: { ...src.customer }, items: src.items.map((i, n) => ({ ...i, ...(src.mode === 'simple' ? { gst: src.calc.lines[n]?.gstRate ?? 0 } : {}), qty: String(i.qty), rate: String(i.rate), discount: String(i.discount || 0) })),
      ...(query.edit ? { date: src.date, payStatus: paid >= src.calc.grand ? 'paid' : paid > 0 ? 'partial' : 'pending', paidAmt: paid > 0 && paid < src.calc.grand ? String(paid) : '', payMode: src.payments[0]?.mode || 'Cash', payDate: src.payments[0] && src.payments[0].date !== todayISO() ? src.payments[0].date : '' } : {}),
    }
  }
  const c = data.customers.find((x) => x.id === query.customer)
  if (c) base.customer = { ...blankCustomer(), ...c }
  return base
}

export function BillNew() {
  const { data, business, dispatch } = useStore()
  const { query } = useRoute()
  const toast = useToast()
  const editing = data.invoices.find((i) => i.id === query.edit && isMine(i))
  const [draft, setDraft] = useState(() => initialDraft({ query, data, business }))
  const [err, setErr] = useState({})
  const [saving, setSaving] = useState(false)
  const step = query.step === '2' ? 2 : 1
  const set = (p) => setDraft((d) => ({ ...d, ...p }))
  const setCust = (p) => setDraft((d) => ({ ...d, customer: { ...d.customer, ...p } }))
  const number = editing ? editing.number : nextNumber(business)
  const gst = draft.mode === 'gst'
  const close = () => go(editing ? `/invoice/${editing.id}` : '/')

  const calc = useMemo(() => calcInvoice({ items: draft.items, mode: draft.mode, bizState: business.stateCode, custState: draft.customer.stateCode, registered: !business.nonGst }), [draft.items, draft.mode, draft.customer.stateCode, business.stateCode, business.nonGst])
  const liveInv = { number, date: draft.date, mode: draft.mode, customer: draft.customer, vehicle: draft.vehicle, calc, payments: [], items: draft.items }
  const focusInvalid = () => requestAnimationFrame(() => document.querySelector('.modal [aria-invalid="true"]')?.focus())

  const next = (e) => {
    e.preventDefault()
    const c = draft.customer; const er = {}
    if (!c.legalName.trim()) er.legalName = 'Enter the customer\u2019s legal name'
    if (gst && !checkGstin(c.gstin).ok) er.gstin = 'A GST invoice needs a valid GSTIN'
    if (!c.stateCode) er.stateCode = 'Choose the state, it decides CGST+SGST or IGST'
    setErr(er)
    if (Object.keys(er).length) return focusInvalid()
    setQuery({ step: '2' }); document.querySelector('.modal__body')?.scrollTo({ top: 0 })
  }

  const generate = () => {
    const er = {}
    if (!draft.items.length) er.items = 'Add at least one product'
    else if (draft.items.some((i) => !(num(i.qty) > 0) || !(num(i.rate) > 0))) er.items = 'Every item needs a quantity and a rate above zero'
    if (draft.payStatus === 'partial' && !(num(draft.paidAmt) > 0 && num(draft.paidAmt) < calc.grand)) er.paid = `Enter an amount below ${inr(calc.grand)}`
    setErr(er)
    if (Object.keys(er).length) { requestAnimationFrame(() => document.querySelector('.modal .field__msg--err')?.scrollIntoView({ block: 'center' })); return }
    setSaving(true)
    const customer = { ...draft.customer, id: draft.customer.id || uid('cus'), gstStatus: draft.gstStatus || draft.customer.gstStatus }
    const amount = draft.payStatus === 'paid' ? calc.grand : draft.payStatus === 'partial' ? num(draft.paidAmt) : 0
    const inv = buildInvoice({ biz: business, number, id: editing?.id, customer, draft: { ...draft, payments: paymentsFor({ previous: editing?.payments, amount, date: draft.payDate || todayISO(), mode: draft.payMode }) } })
    dispatch({ type: 'saveInvoice', invoice: inv, customer, bump: !editing })
    toast(editing ? `${inv.number} updated` : `${inv.number} created`)
    go(`/invoice/${inv.id}`)
  }

  const footer = step === 1
    ? <><Button onClick={close}>Cancel</Button><Button type="submit" variant="ink" form="bill-step1">Next: add items</Button></>
    : <>
        <p className="modal__total"><span>Total</span><strong className="fig">&#8377;{inr(calc.grand)}</strong></p>
        <Button onClick={() => setQuery({ step: '' })}>Back</Button>
        <Button variant="ink" onClick={generate} disabled={saving}>{editing ? 'Save changes' : 'Generate bill'}</Button>
      </>

  return (
    <Modal wide title={editing ? `Edit ${editing.number}` : 'Create new bill'} onClose={close} footer={footer}>
      <div className="steps" aria-label="Progress"><span aria-current={step === 1 ? 'step' : undefined}>1 Customer</span><span aria-current={step === 2 ? 'step' : undefined}>2 Items and tax</span></div>
      <div className="billdlg">
        <div className="billdlg__form">
          {step === 1
            ? <Step1 draft={draft} set={set} setCust={setCust} business={business} data={data} number={number} err={err} setErr={setErr} onSubmit={next} gst={gst} />
            : <Step2 draft={draft} set={set} calc={calc} business={business} products={data.products} err={err} setErr={setErr} gst={gst} />}
        </div>
        <aside className="billdlg__sheet" aria-label="Bill preview"><InvoiceSheet inv={liveInv} biz={business} paper="a4" live /></aside>
      </div>
    </Modal>
  )
}

function Step1({ draft, set, setCust, business, data, number, err, setErr, onSubmit, gst }) {
  const [q, setQ] = useState('')
  const c = draft.customer
  const recents = useMemo(() => {
    const last = new Map()
    for (const i of data.invoices) if (i.customer.id && !last.has(i.customer.id)) last.set(i.customer.id, i.date)
    return [...data.customers].sort((a, b) => (last.get(b.id) || '').localeCompare(last.get(a.id) || '')).slice(0, 4)
  }, [data])
  const hits = q ? data.customers.filter((x) => [x.legalName, x.tradeName, x.phone, x.gstin].some((v) => (v || '').toLowerCase().includes(q.toLowerCase()))).slice(0, 5) : []
  const pick = (x) => { set({ customer: { ...blankCustomer(), ...x }, gstStatus: x.gstStatus || '' }); setErr({}); setQ('') }

  return (
    <form id="bill-step1" className="pform" onSubmit={onSubmit} noValidate>
      <section className="pform__sec" aria-labelledby="b1">
        <h3 id="b1"><span className="pform__n">1</span>Bill details</h3>
        {!business.nonGst && <Segmented showLabel label="Bill type" value={draft.mode} onChange={(v) => set({ mode: v })} options={[{ value: 'gst', label: 'GST invoice' }, { value: 'simple', label: 'Simple bill' }]} />}
        <div className="pform__two">
          <div className="field"><span className="field__label">Invoice number</span><p className="billno fig">{number}</p></div>
          <Field label="Date" name="date" type="date" value={draft.date} onChange={(e) => set({ date: e.target.value })} />
        </div>
      </section>

      <section className="pform__sec" aria-labelledby="b2">
        <h3 id="b2"><span className="pform__n">2</span>Who is it for?</h3>
        {data.customers.length > 0 && (
          <div className="field">
            <label className="field__label" htmlFor="b-find">Pick a saved customer</label>
            <input id="b-find" className="input" type="search" autoComplete="off" placeholder="Search by name, phone or GSTIN" value={q} onChange={(e) => setQ(e.target.value)} />
            {q ? (
              <ul className="picker__list picker__list--flow" role="listbox" aria-label="Matching customers">
                {hits.length ? hits.map((x) => <li key={x.id} role="option" aria-selected="false"><button type="button" className="picker__opt" onClick={() => pick(x)}><span>{x.tradeName || x.legalName}</span><span className="fig muted">{x.gstin || x.phone}</span></button></li>) : <li className="picker__none">No saved customer matches</li>}
              </ul>
            ) : (
              <div className="quick" role="group" aria-label="Recent customers">
                {recents.map((x) => <button key={x.id} type="button" className="quick__b" aria-pressed={c.id === x.id} onClick={() => pick(x)}>{x.tradeName || x.legalName}</button>)}
              </div>
            )}
          </div>
        )}
        {gst && (
          <>
            <GstinLookup value={c.gstin} status={draft.gstStatus || c.gstStatus} label="Distributor GSTIN"
              onChange={(v) => { setCust({ gstin: v }); if (err.gstin) setErr({ ...err, gstin: '' }) }}
              onResult={(r) => { setCust({ stateCode: r.stateCode, ...(r.legalName ? { legalName: r.legalName } : {}), ...(r.tradeName ? { tradeName: r.tradeName } : {}), ...(r.address ? { address: r.address } : {}) }); set({ gstStatus: r.status || '' }) }} />
            {err.gstin && <p className="field__msg field__msg--err" role="alert">{err.gstin}</p>}
          </>
        )}
        <Field label="Legal name" name="legal" autoComplete="off" value={c.legalName} onChange={(e) => setCust({ legalName: e.target.value })} error={err.legalName} />
        <div className="pform__two">
          <Field label="Trade name (optional)" name="trade" autoComplete="off" value={c.tradeName} onChange={(e) => setCust({ tradeName: e.target.value })} />
          <Field label="Phone">{(a) => <div className="money"><span aria-hidden="true">+91</span><input {...a} className="input input--phone fig" name="tel" type="tel" inputMode="numeric" autoComplete="off" value={c.phone} onChange={(e) => setCust({ phone: e.target.value.replace(/\D/g, '').slice(0, 10) })} /></div>}</Field>
        </div>
      </section>

      <section className="pform__sec" aria-labelledby="b3">
        <h3 id="b3"><span className="pform__n">3</span>Where is it going?</h3>
        <Field label="State" error={err.stateCode} hint={c.stateCode ? `Tax on this bill: ${!business.nonGst ? (c.stateCode !== business.stateCode ? 'IGST' : 'CGST + SGST') : 'none'}` : 'It decides CGST + SGST or IGST'}>
          {(a) => <Select {...a} name="state" value={c.stateCode} onChange={(e) => setCust({ stateCode: e.target.value })} options={[{ value: '', label: 'Choose state' }, ...STATE_LIST.map((s) => ({ value: s.code, label: `${s.code} ${s.name}` }))]} />}
        </Field>
        <Field label="Address (optional)">{(a) => <textarea {...a} className="input input--area" rows="2" name="address" value={c.address} onChange={(e) => setCust({ address: e.target.value })} />}</Field>
        <Field label="Transport or vehicle number (optional)" name="vehicle" autoComplete="off" autoCapitalize="characters" value={draft.vehicle} onChange={(e) => set({ vehicle: e.target.value.toUpperCase() })} />
      </section>
    </form>
  )
}

function Step2({ draft, set, calc, business, products, err, setErr, gst }) {
  const [q, setQ] = useState('')
  const taxed = !business.nonGst
  const showTax = gst || calc.tax > 0
  const hits = products.filter((p) => !q || [p.name, p.brand, p.hsn, p.shade].some((v) => (v || '').toLowerCase().includes(q.toLowerCase()))).slice(0, 5)
  const add = (p) => { set({ items: [...draft.items, { key: uid('ln'), productId: p.id, name: p.name, hsn: p.hsn, unit: p.unit, pack: p.pack, qty: '1', rate: String(p.price), discount: '0', gst: p.gst ?? '' }] }); setQ(''); setErr({ ...err, items: '' }) }
  const upd = (i, patch) => set({ items: draft.items.map((it, n) => (n === i ? { ...it, ...patch } : it)) })
  const dec = (s) => s.replace(/[^0-9.]/g, '')

  return (
    <div className="pform">
      <section className="pform__sec" aria-labelledby="b4">
        <h3 id="b4"><span className="pform__n">1</span>Add products</h3>
        <div className="field">
          <label className="field__label" htmlFor="b-prod">Search your catalog</label>
          <div className="search"><Icon name="search" size={18} /><input id="b-prod" className="input" type="search" autoComplete="off" placeholder="Name, brand, HSN or shade" value={q} onChange={(e) => setQ(e.target.value)} aria-invalid={!!err.items || undefined} aria-describedby="b-prod-m" /></div>
          <p id="b-prod-m" className={`field__msg${err.items ? ' field__msg--err' : ''}`} role={err.items ? 'alert' : undefined}>{err.items || ''}</p>
          <ul className="picker__list picker__list--flow" aria-label="Products to add">
            {hits.length ? hits.map((p) => (
              <li key={p.id}><button type="button" className="picker__opt" aria-label={`Add ${p.name}`} onClick={() => add(p)}>
                <span>{p.name}<span className="muted"> {p.pack ? `${p.pack} ${p.unit}` : p.unit}</span></span><span className="picker__add fig">&#8377;{inr(p.price)}<Icon name="plus" size={16} /></span>
              </button></li>
            )) : <li className="picker__none">{products.length ? 'No product matches' : 'Your catalog is empty. Add products from the Products tab.'}</li>}
          </ul>
        </div>
      </section>

      {draft.items.length > 0 && (
        <section className="pform__sec" aria-labelledby="b5">
          <h3 id="b5"><span className="pform__n">2</span>Quantity and rate</h3>
          <ul className="lines">
            {draft.items.map((it, i) => (
              <li className="line" key={it.key || i}>
                <div className="line__top">
                  <div><span className="line__name">{it.name}</span><span className="line__sub">{[taxed && it.hsn && `HSN ${it.hsn}`, it.pack && `${it.pack} ${it.unit}`, taxed && `GST ${rateOf(it, draft.mode)}%`].filter(Boolean).join(', ')}</span></div>
                  <Button variant="bare" icon="x" className="btn--icon" aria-label={`Remove ${it.name}`} onClick={() => set({ items: draft.items.filter((_, n) => n !== i) })} />
                </div>
                <div className="line__grid">
                  <div className="field"><span className="field__label">Quantity</span>
                    <div className="stepper">
                      <button type="button" aria-label={`One less, ${it.name}`} onClick={() => upd(i, { qty: String(Math.max(1, num(it.qty) - 1)) })}>&minus;</button>
                      <input className="fig" aria-label={`Quantity, ${it.name}`} inputMode="decimal" value={it.qty} onChange={(e) => upd(i, { qty: dec(e.target.value) })} />
                      <button type="button" aria-label={`One more, ${it.name}`} onClick={() => upd(i, { qty: String(num(it.qty) + 1) })}>+</button>
                    </div>
                  </div>
                  <label className="field"><span className="field__label">Rate</span><span className="money"><span aria-hidden="true">&#8377;</span><input className="input input--cell input--rs fig" aria-label={`Rate, ${it.name}`} inputMode="decimal" value={it.rate} onChange={(e) => upd(i, { rate: dec(e.target.value) })} /></span></label>
                  <label className="field"><span className="field__label">Discount</span><span className="money money--end"><input className="input input--cell fig" aria-label={`Discount percent, ${it.name}`} inputMode="decimal" value={it.discount} onChange={(e) => upd(i, { discount: String(Math.min(100, num(dec(e.target.value)))) })} /><span aria-hidden="true">%</span></span></label>
                  {taxed && <label className="field"><span className="field__label">GST</span><Select aria-label={`GST percent, ${it.name}`} value={String(rateOf(it, draft.mode))} onChange={(e) => upd(i, { gst: Number(e.target.value) })} options={slabOptions(rateOf(it, draft.mode))} /></label>}
                </div>
                <p className="line__amt"><span>Line total</span><span className="fig">&#8377;{inr(calc.lines[i]?.taxable || 0)}</span></p>
              </li>
            ))}
          </ul>
        </section>
      )}

      {draft.items.length > 0 && (
        <section className="pform__sec" aria-labelledby="b6">
          <h3 id="b6"><span className="pform__n">3</span>Tax</h3>
          {showTax ? (
            <>
              <p className="taxbox__why">{calc.inter ? `Sold from ${STATES[business.stateCode] || 'your state'} to ${STATES[draft.customer.stateCode]}: IGST applies.` : `Sold within ${STATES[business.stateCode] || 'your state'}: tax splits into CGST and SGST.`}</p>
              <table className="tbl tbl--mini">
                <thead><tr><th scope="col">HSN</th><th scope="col" className="r">Taxable</th><th scope="col" className="r">Rate</th>{calc.inter ? <th scope="col" className="r">IGST</th> : <><th scope="col" className="r">CGST</th><th scope="col" className="r">SGST</th></>}</tr></thead>
                <tbody>{calc.hsn.map((h) => (<tr key={`${h.hsn}${h.rate}`}><td className="fig">{h.hsn}</td><td className="r fig">{inr(h.taxable)}</td><td className="r fig">{h.rate}%</td>{calc.inter ? <td className="r fig">{inr(h.igst)}</td> : <><td className="r fig">{inr(h.cgst)}</td><td className="r fig">{inr(h.sgst)}</td></>}</tr>))}</tbody>
              </table>
            </>
          ) : <p className="taxbox__why">{taxed ? 'No GST on these items.' : 'Your shop is set up without GST, so no tax is added.'}</p>}
          <dl className="totals">
            <div><dt>Subtotal</dt><dd className="fig">{inr(calc.gross)}</dd></div>
            <div><dt>Total discount</dt><dd className="fig">-{inr(calc.discount)}</dd></div>
            {showTax && <div><dt>Tax</dt><dd className="fig">{inr(calc.tax)}</dd></div>}
            <div><dt>Round off</dt><dd className="fig">{calc.roundOff > 0 ? '+' : ''}{inr(calc.roundOff)}</dd></div>
            <div className="totals__grand"><dt>Grand total</dt><dd className="fig">&#8377;{inr(calc.grand)}</dd></div>
          </dl>
        </section>
      )}

      <section className="pform__sec" aria-labelledby="b7">
        <h3 id="b7"><span className="pform__n">{draft.items.length ? 4 : 2}</span>Payment</h3>
        <Choice label="Status" value={draft.payStatus} onChange={(v) => set({ payStatus: v, payDate: '' })} options={[{ value: 'paid', label: 'Paid' }, { value: 'partial', label: 'Partial' }, { value: 'pending', label: 'On credit' }]} />
        {draft.payStatus === 'partial' && (
          <Field label="Amount paid" error={err.paid}>
            {(a) => <div className="money"><span aria-hidden="true">&#8377;</span><input {...a} className="input input--money fig" name="paid" inputMode="decimal" autoComplete="off" value={draft.paidAmt} onChange={(e) => set({ paidAmt: dec(e.target.value) })} /></div>}
          </Field>
        )}
        {draft.payStatus !== 'pending' && <Choice label="Paid by" value={draft.payMode} onChange={(v) => set({ payMode: v })} options={MODES.map((m) => ({ value: m, label: m }))} />}
        {draft.payStatus !== 'pending' && <PaymentDate value={draft.payDate} onChange={(v) => set({ payDate: v })} />}
      </section>
    </div>
  )
}
export { fmtDate }