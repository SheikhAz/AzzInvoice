import { useCallback, useMemo, useState } from 'react'
import { useStore } from '../store'
import { setQuery, useRoute } from '../lib/router'
import { Button, Choice, Empty, Field, Icon, PageHead, Skeleton, useToast } from '../components/ui'
import { Modal } from '../components/Modal'
import { UNITS, inr, slabOptions, uid } from '../lib/gst'

const blank = () => ({ id: uid('prd'), name: '', brand: '', hsn: '', unit: 'Litre', pack: '', price: '', shade: '' })
// A new product in a GST-registered shop starts at 18%, the rate for paints.
const PACKS = { Litre: [1, 4, 10, 20], ML: [100, 200, 500], Kg: [1, 5, 10, 20, 40], Piece: [1, 6, 12], Tin: [1, 4, 10], Bucket: [10, 20], Carton: [6, 12, 24] }
const HSN = ['3208', '3209', '3210', '3214', '3814']

function ProductDialog({ initial, isNew, registered, onSave, onClose }) {
  const [p, setP] = useState(initial)
  const [err, setErr] = useState({})
  const set = (x) => setP((o) => ({ ...o, ...x }))
  const price = parseFloat(p.price) || 0

  const submit = (e) => {
    e.preventDefault()
    const er = {}
    if (!p.name.trim()) er.name = 'Enter the product name'
    if (p.hsn && !/^\d{4,8}$/.test(p.hsn)) er.hsn = 'HSN is 4 to 8 digits'
    if (!(price > 0)) er.price = 'Enter the price of one pack'
    setErr(er)
    if (Object.keys(er).length) { requestAnimationFrame(() => document.querySelector('.modal [aria-invalid="true"]')?.focus()); return }
    onSave({ ...p, name: p.name.trim(), price })
  }

  return (
    <Modal title={isNew ? 'Add a product' : 'Edit product'} onClose={onClose}
      footer={<><Button onClick={onClose}>Cancel</Button><Button type="submit" variant="ink" form="product-form">{isNew ? 'Save product' : 'Save changes'}</Button></>}>
      <form id="product-form" className="pform" onSubmit={submit} noValidate>
        <section className="pform__sec" aria-labelledby="pf1">
          <h3 id="pf1"><span className="pform__n">1</span>What is it?</h3>
          <Field label="Product name" name="product" autoComplete="off" data-autofocus={isNew ? '' : undefined} placeholder="Interior emulsion, bright white" value={p.name} onChange={(e) => set({ name: e.target.value })} error={err.name} />
          <div className="pform__two">
            <Field label="Brand (optional)" name="brand" autoComplete="off" value={p.brand} onChange={(e) => set({ brand: e.target.value })} />
            <Field label="Shade or batch (optional)" name="shade" autoComplete="off" value={p.shade} onChange={(e) => set({ shade: e.target.value })} />
          </div>
        </section>

        <section className="pform__sec" aria-labelledby="pf2">
          <h3 id="pf2"><span className="pform__n">2</span>How is it sold?</h3>
          <Choice label="Unit" value={p.unit} onChange={(u) => set({ unit: u })} options={UNITS.map((u) => ({ value: u, label: u }))} />
          <div className="field">
            <label className="field__label" htmlFor="pf-pack">Pack size</label>
            <div className="pform__pack">
              <input id="pf-pack" className="input fig" name="pack" inputMode="decimal" autoComplete="off" value={p.pack} onChange={(e) => set({ pack: e.target.value.replace(/[^0-9.]/g, '') })} />
              <span className="pform__unit">{p.unit}</span>
            </div>
            <div className="quick" role="group" aria-label="Common pack sizes">
              {(PACKS[p.unit] || []).map((n) => <button key={n} type="button" className="quick__b" aria-pressed={String(p.pack) === String(n)} onClick={() => set({ pack: String(n) })}>{n} {p.unit}</button>)}
            </div>
          </div>
          <Field label={registered ? 'Price of one pack (before GST)' : 'Price of one pack'} hint={registered ? 'GST is added on top, on GST and simple bills' : undefined} error={err.price}>
            {(a) => <div className="money"><span aria-hidden="true">&#8377;</span><input {...a} className="input input--money fig" name="price" inputMode="decimal" autoComplete="off" placeholder="0.00" value={p.price} onChange={(e) => set({ price: e.target.value.replace(/[^0-9.]/g, '') })} /></div>}
          </Field>
          {registered && <Choice label="GST on this product" value={p.gst == null ? '' : String(p.gst)} onChange={(v) => set({ gst: Number(v) })} options={slabOptions(p.gst)} />}
        </section>

        <section className="pform__sec" aria-labelledby="pf3">
          <h3 id="pf3"><span className="pform__n">3</span>HSN code</h3>
          <div className="field">
            <label className="field__label" htmlFor="pf-hsn">HSN code (optional)</label>
            <input id="pf-hsn" className="input fig" name="hsn" inputMode="numeric" autoComplete="off" aria-invalid={!!err.hsn || undefined} aria-describedby="pf-hsn-m" value={p.hsn} onChange={(e) => set({ hsn: e.target.value.replace(/\D/g, '').slice(0, 8) })} />
            <p id="pf-hsn-m" className={`field__msg${err.hsn ? ' field__msg--err' : ''}`}>{err.hsn || 'Tap a common paint code, or type your own'}</p>
            <div className="quick" role="group" aria-label="Common HSN codes">
              {HSN.map((h) => <button key={h} type="button" className="quick__b fig" aria-pressed={p.hsn === h} onClick={() => set({ hsn: h })}>{h}</button>)}
            </div>
          </div>
        </section>

        <p className="pform__sum" aria-live="polite">
          <span className="pform__sumname">{p.name.trim() || 'New product'}{p.pack ? `, ${p.pack} ${p.unit}` : ''}</span>
          <span className="fig">{price > 0 ? `\u20B9${inr(price)}${registered ? (p.gst == null ? ' before GST' : ` + ${p.gst}% GST`) : ''}` : ''}</span>
        </p>
      </form>
    </Modal>
  )
}

export function Products() {
  const { state, data, business, dispatch } = useStore()
  const registered = !business.nonGst
  const { query } = useRoute()
  const toast = useToast()
  const q = (query.q || '').toLowerCase()
  const brand = query.brand || ''
  const editId = query.edit
  const brands = useMemo(() => [...new Set(data.products.map((p) => p.brand).filter(Boolean))], [data.products])
  const rows = useMemo(() => data.products.filter((p) => (!brand || p.brand === brand) && (!q || [p.name, p.brand, p.hsn, p.shade].some((v) => (v || '').toLowerCase().includes(q)))), [data.products, q, brand])
  const closeDialog = useCallback(() => setQuery({ edit: '' }), [])
  const editing = editId === 'new' ? { ...blank(), ...(registered ? { gst: 18 } : {}) } : data.products.find((p) => p.id === editId)

  const del = (p) => {
    dispatch({ type: 'deleteProduct', id: p.id })
    toast(`Deleted ${p.name}`, { label: 'Undo', run: () => dispatch({ type: 'restoreProduct', product: p }) })
  }
  return (
    <>
      <PageHead title="Products"><Button variant="ink" icon="plus" onClick={() => setQuery({ edit: 'new' })}>Add product</Button></PageHead>
      {editing && <ProductDialog key={editing.id} initial={editing} isNew={editId === 'new'} registered={registered} onClose={closeDialog} onSave={(product) => { dispatch({ type: 'saveProduct', product }); closeDialog() }} />}
      <div className="toolbar">
        <div className="search"><Icon name="search" size={18} /><input className="input" type="search" name="q" aria-label="Search products" placeholder="Name, brand, HSN or shade" value={query.q || ''} onChange={(e) => setQuery({ q: e.target.value })} /></div>
        {brands.length > 1 && (
          <div className="chips" role="group" aria-label="Brand">
            <button type="button" className="chip" aria-pressed={!brand} onClick={() => setQuery({ brand: '' })}>All brands</button>
            {brands.map((b) => <button key={b} type="button" className="chip" aria-pressed={brand === b} onClick={() => setQuery({ brand: b })}>{b}</button>)}
          </div>
        )}
      </div>
      {state.status === 'loading' ? <Skeleton rows={6} />
        : data.products.length === 0 ? <Empty title="No products yet" action={<Button variant="ink" icon="plus" onClick={() => setQuery({ edit: 'new' })}>Add your first product</Button>}>Add each product with its HSN code, pack size and price. {registered ? 'Set its GST rate too, and it is added on your bills.' : ''}</Empty>
        : rows.length === 0 ? <Empty title="No match">Try another name, brand or HSN.</Empty>
        : (
          <table className="tbl tbl--stack tbl--products">
            <thead><tr><th scope="col">Product</th><th scope="col">HSN</th><th scope="col">Pack</th>{registered && <th scope="col">GST</th>}<th scope="col" className="r">{registered ? 'Price before GST' : 'Price'}</th><th scope="col"><span className="visually-hidden">Actions</span></th></tr></thead>
            <tbody>
              {rows.map((p) => (
                <tr key={p.id}>
                  <td data-label="Product" className="tbl__main"><span className="tbl__name">{p.name}</span><span className="tbl__sub">{[p.brand, p.shade].filter(Boolean).join(', ')}</span></td>
                  <td data-label="HSN" className="p-hsn fig">{p.hsn || 'None'}</td>
                  <td data-label="Pack" className="p-pack fig">{p.pack ? `${p.pack} ${p.unit}` : p.unit}</td>
                  {registered && <td data-label="GST" className="p-gst fig">{p.gst == null ? 'None' : `${p.gst}%`}</td>}
                  <td data-label="Price" className="r fig tbl__amt">&#8377;{inr(p.price)}</td>
                  <td className="tbl__act">
                    <Button variant="bare" icon="edit" aria-label={`Edit ${p.name}`} className="btn--icon" onClick={() => setQuery({ edit: p.id })} />
                    <Button variant="bare" icon="trash" aria-label={`Delete ${p.name}`} className="btn--icon" onClick={() => del(p)} />
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
    </>
  )
}