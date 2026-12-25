import { useMemo } from 'react'
import { useStore } from '../store'
import { A, go } from '../lib/router'
import { Button, Empty, ErrorBox, Skeleton, Icon } from '../components/ui'
import { InvoiceTable } from '../components/InvoiceTable'
import { dueOf, inr0, todayISO } from '../lib/gst'
import { sampleSet } from '../lib/sample'

export function Home() {
  const { state, data, business, dispatch } = useStore()
  const { invoices } = data
  const fig = useMemo(() => {
    const today = todayISO(); const month = today.slice(0, 7)
    const sum = (list, f) => list.reduce((a, i) => a + f(i), 0)
    const mi = invoices.filter((i) => i.date.startsWith(month))
    return {
      today: sum(invoices.filter((i) => i.date === today), (i) => i.calc.grand),
      month: sum(mi, (i) => i.calc.grand),
      gst: sum(mi, (i) => i.calc.tax),
      due: sum(invoices, dueOf),
    }
  }, [invoices])

  if (state.status === 'loading') return <Skeleton rows={5} />
  if (state.status === 'error') return <ErrorBox title="Your saved data could not be read" action={<Button onClick={() => { localStorage.removeItem('rangbill.v1'); location.reload() }}>Start fresh</Button>}>The browser would not give back what was saved. If you have a backup file, restore it from Settings after starting fresh.</ErrorBox>

  const cells = [
    { l: 'Today\u2019s sales', v: fig.today, t: 'gain' }, { l: 'This month', v: fig.month, t: 'gain' },
    { l: business.nonGst ? 'Tax collected' : 'GST collected', v: fig.gst, t: 'info' }, { l: 'Pending udhaar', v: fig.due, t: 'loss', to: '/customers?due=1' },
  ]
  return (
    <>
      <div className="homehead">
        <div><h1>{business.owner ? `Hello, ${business.owner.split(' ')[0]}` : 'Today'}</h1><p className="lead">Bills for {business.name}</p></div>
        <div className="homehead__btns">
          <Button icon="file" onClick={() => go('/bill/quick')}>Quick bill</Button>
          <Button variant="ink" icon="plus" onClick={() => go('/bill/new')}>Create new bill</Button>
        </div>
      </div>

      <dl className="ledgerstrip stock">
        {cells.map((c) => (
          <div key={c.l} className="ledgerstrip__c">
            <dt>{c.to ? <A to={c.to}>{c.l}</A> : c.l}</dt>
            <dd className={`fig num--${c.t}`}><span className="rs">&#8377;</span>{inr0(c.v)}</dd>
          </div>
        ))}
      </dl>

      <nav className="shortcuts" aria-label="Shortcuts">
        <A to="/customers" className="btn btn--card"><Icon name="users" size={18} />Customers</A>
        <A to="/products" className="btn btn--card"><Icon name="box" size={18} />Products</A>
        <A to="/customers?due=1" className="btn btn--card"><Icon name="file" size={18} />Pending ledger</A>
        <A to="/settings?s=export" className="btn btn--card"><Icon name="download" size={18} />Monthly export</A>
      </nav>

      <section className="block" aria-labelledby="recent">
        <div className="block__head"><h2 id="recent">Recent invoices</h2>{invoices.length > 0 && <A to="/invoices">See all</A>}</div>
        {invoices.length === 0 ? (
          <Empty title="No bills yet" action={<div className="empty__acts"><Button variant="ink" icon="plus" onClick={() => go('/bill/new')}>Create your first bill</Button><Button onClick={() => { const s = sampleSet(business); dispatch({ type: 'seed', customers: s.customers, products: s.products, invoices: s.invoices, next: s.next }) }}>Try with sample paint-shop data</Button></div>}>
            Your bills show up here with their payment status. Sample data can be removed from Settings.
          </Empty>
        ) : <InvoiceTable invoices={invoices.slice(0, 6)} />}
      </section>
    </>
  )
}
