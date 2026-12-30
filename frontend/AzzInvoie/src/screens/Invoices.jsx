import { useMemo } from 'react'
import { useStore } from '../store'
import { go, setQuery, useRoute } from '../lib/router'
import { Button, Empty, PageHead, Segmented, Skeleton, useToast, Icon } from '../components/ui'
import { InvoiceTable, RowMenu } from '../components/InvoiceTable'
import { statusOf, dueOf, inr0, hasTax } from '../lib/gst'

const TYPES = [{ value: 'all', label: 'All' }, { value: 'gst', label: 'GST' }, { value: 'simple', label: 'Simple' }]
const PAY = [{ value: 'all', label: 'All' }, { value: 'paid', label: 'Paid' }, { value: 'pending', label: 'Pending' }]
const CLEAR = { q: '', t: '', s: '', from: '', to: '', r: '' }

export function Invoices() {
  const { state, data, dispatch } = useStore()
  const { query } = useRoute()
  const toast = useToast()
  const t = query.t || 'all'
  const s = query.s || 'all'
  const q = (query.q || '').trim().toLowerCase()
  const { from = '', to = '' } = query
  const rangeOpen = query.r === '1' || !!(from || to)
  const filtered = t !== 'all' || s !== 'all' || q || from || to

  const list = useMemo(() => data.invoices.filter((i) => {
    if (t !== 'all' && hasTax(i) !== (t === 'gst')) return false
    if (s === 'paid' && statusOf(i) !== 'paid') return false
    if (s === 'pending' && statusOf(i) === 'paid') return false
    if (from && i.date < from) return false
    if (to && i.date > to) return false
    if (q && ![i.number, i.customer.legalName, i.customer.tradeName, i.customer.gstin].some((v) => (v || '').toLowerCase().includes(q))) return false
    return true
  }), [data.invoices, t, s, q, from, to])

  const billed = list.reduce((a, i) => a + i.calc.grand, 0)
  const pending = list.reduce((a, i) => a + dueOf(i), 0)

  const del = (inv) => {
    dispatch({ type: 'deleteInvoice', id: inv.id })
    toast(`Deleted ${inv.number}`, { label: 'Undo', run: () => dispatch({ type: 'restoreInvoice', invoice: inv }) })
  }

  return (
    <>
      <PageHead title="Invoices"><Button icon="file" onClick={() => go('/bill/quick')}>Quick bill</Button><Button variant="ink" icon="plus" onClick={() => go('/bill/new')}>Create new bill</Button></PageHead>

      <section className="filters stock" aria-label="Find invoices">
        <div className="search"><Icon name="search" size={18} /><input className="input" type="search" name="q" aria-label="Search invoices" placeholder="Invoice number, customer or GSTIN" value={query.q || ''} onChange={(e) => setQuery({ q: e.target.value })} /></div>
        <div className="filters__row">
          <Segmented showLabel label="Bill type" value={t} onChange={(v) => setQuery({ t: v === 'all' ? '' : v })} options={TYPES} />
          <Segmented showLabel label="Payment" value={s} onChange={(v) => setQuery({ s: v === 'all' ? '' : v })} options={PAY} />
          <button type="button" className="filters__range" aria-expanded={rangeOpen} onClick={() => setQuery({ r: rangeOpen ? '' : '1', ...(rangeOpen ? { from: '', to: '' } : {}) })}>
            <Icon name="file" size={18} />Date range<Icon name="chevron" size={16} />
          </button>
        </div>
        {rangeOpen && (
          <div className="filters__dates">
            <label className="field__label">From<input className="input" type="date" value={from} max={to || undefined} onChange={(e) => setQuery({ from: e.target.value })} /></label>
            <label className="field__label">To<input className="input" type="date" value={to} min={from || undefined} onChange={(e) => setQuery({ to: e.target.value })} /></label>
          </div>
        )}
        {filtered && <button type="button" className="linkbtn filters__clear" onClick={() => setQuery(CLEAR)}>Clear all filters</button>}
      </section>

      {state.status === 'loading' ? <Skeleton rows={6} />
        : data.invoices.length === 0 ? <Empty title="No invoices yet" action={<Button variant="ink" icon="plus" onClick={() => go('/bill/new')}>Create a bill</Button>}>Every bill you make is listed here, searchable by number, customer or GSTIN.</Empty>
        : list.length === 0 ? <Empty title="Nothing matches" action={<Button onClick={() => setQuery(CLEAR)}>Clear filters</Button>}>Try a different number or name, or clear the filters.</Empty>
        : (
          <>
            <dl className="resultbar" aria-live="polite">
              <div><dt>Showing</dt><dd className="fig">{list.length} of {data.invoices.length}</dd></div>
              <div><dt>Billed</dt><dd className="fig">&#8377;{inr0(billed)}</dd></div>
              <div><dt>Pending</dt><dd className="fig">&#8377;{inr0(pending)}</dd></div>
            </dl>
            <InvoiceTable invoices={list} actions={(inv) => (
              <RowMenu inv={inv} onDuplicate={(i) => go(`/bill/new?copy=${i.id}`)} onEdit={(i) => go(`/bill/new?edit=${i.id}`)} onPaid={(i) => { dispatch({ type: 'markPaid', id: i.id }); toast(`${i.number} marked paid`) }} onDelete={del} />
            )} />
          </>
        )}
    </>
  )
}