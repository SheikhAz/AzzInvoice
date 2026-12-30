import { num, amountInWords, fmtDate, inr, qtyFmt, STATES, statusOf, hasTax } from '../lib/gst'

/** The bill, as cotton stationery. Used live in Create Bill and as the final preview. */
export function InvoiceSheet({ inv, biz, paper = 'a4', live = false }) {
  const gst = hasTax(inv)
  const k = inv.calc
  const rates = [...new Set(k.lines.map((l) => Number(l.gstRate)))]
  const rateTag = (label, div = 1) => (rates.length === 1 ? `${label} @ ${rates[0] / div}%` : label)
  const status = live ? null : statusOf(inv)
  const c = inv.customer
  const hasLines = k.lines.length > 0
  return (
    <article className={`sheet stock sheet--${paper}`} aria-label={`${gst ? 'Tax invoice' : 'Bill'} ${inv.number}`}>
      {status === 'paid' && <span className="stamp-paid" aria-label="Paid">Paid</span>}
      <header className="sheet__head">
        <div>
          <h2 className="sheet__biz">{biz.name || 'Your shop name'}</h2>
          {biz.address && <p>{biz.address}</p>}
          <p className="sheet__meta">
            {biz.gstin && !biz.nonGst && <span>GSTIN <span className="fig">{biz.gstin}</span></span>}
            {biz.phone && <span>Phone <span className="fig">{biz.phone}</span></span>}
          </p>
        </div>
        <dl className="sheet__id">
          <dt className="sheet__kind">{gst ? 'Tax invoice' : 'Bill'}</dt>
          <dd className="fig sheet__no">{inv.number}</dd>
          <dd>{fmtDate(inv.date)}</dd>
          {inv.vehicle && <dd>Vehicle <span className="fig">{inv.vehicle}</span></dd>}
        </dl>
      </header>

      <section className="sheet__to">
        <h3>Bill to</h3>
        {c.legalName ? (
          <>
            <p className="sheet__strong">{c.legalName}{c.tradeName && c.tradeName !== c.legalName ? ` (${c.tradeName})` : ''}</p>
            {c.address && <p>{c.address}</p>}
            <p className="sheet__meta">
              {c.gstin && <span>GSTIN <span className="fig">{c.gstin}</span></span>}
              {c.stateCode && <span>State {c.stateCode}, {STATES[c.stateCode]}</span>}
              {c.phone && <span>Phone <span className="fig">{c.phone}</span></span>}
            </p>
          </>
        ) : <p className="sheet__blank">Customer details appear here as you type them.</p>}
      </section>

      <table className="sheet__items">
        <thead>
          <tr><th scope="col">Item</th><th scope="col" className="r">Qty</th><th scope="col" className="r">Rate</th>{paper !== 'thermal' && <th scope="col" className="r">Disc.</th>}<th scope="col" className="r">Amount</th></tr>
        </thead>
        <tbody>
          {hasLines ? k.lines.map((l, i) => (
            <tr key={i}>
              <td>
                <span className="sheet__strong">{l.name || 'Item'}</span>
                <span className="sheet__sub">{[gst && l.hsn && `HSN ${l.hsn}`, l.pack && `${l.pack} ${l.unit}`, gst && `GST ${l.gstRate}%`, num(l.discount) > 0 && `Disc ${l.discount}%`].filter(Boolean).join(', ')}</span>
              </td>
              <td className="r fig">{qtyFmt(l.qty)}</td>
              <td className="r fig">{inr(l.rate)}</td>
              {paper !== 'thermal' && <td className="r fig">{l.discount ? `${l.discount}%` : ''}</td>}
              <td className="r fig">{inr(l.taxable)}</td>
            </tr>
          )) : <tr><td colSpan={paper === 'thermal' ? 4 : 5} className="sheet__blank">Items you add land here.</td></tr>}
        </tbody>
      </table>

      <div className="sheet__sum">
        {gst && hasLines && paper !== 'thermal' && (
          <table className="sheet__hsn">
            <thead><tr><th scope="col">HSN</th><th scope="col" className="r">Taxable</th><th scope="col" className="r">Rate</th><th scope="col" className="r">{k.inter ? 'IGST' : 'CGST + SGST'}</th></tr></thead>
            <tbody>
              {k.hsn.map((h) => (
                <tr key={`${h.hsn}${h.rate}`}><td className="fig">{h.hsn}</td><td className="r fig">{inr(h.taxable)}</td><td className="r fig">{h.rate}%</td><td className="r fig">{inr(h.igst + h.cgst + h.sgst)}</td></tr>
              ))}
            </tbody>
          </table>
        )}
        <dl className="sheet__tot">
          <div><dt>Subtotal</dt><dd className="fig">{inr(k.gross)}</dd></div>
          {k.discount > 0 && <div><dt>Discount</dt><dd className="fig">-{inr(k.discount)}</dd></div>}
          {gst && <div><dt>Taxable value</dt><dd className="fig">{inr(k.taxable)}</dd></div>}
          {gst && (k.inter
            ? <div><dt>{rateTag('IGST')}</dt><dd className="fig">{inr(k.igst)}</dd></div>
            : <><div><dt>{rateTag('CGST', 2)}</dt><dd className="fig">{inr(k.cgst)}</dd></div><div><dt>{rateTag('SGST', 2)}</dt><dd className="fig">{inr(k.sgst)}</dd></div></>)}
          {hasLines && k.roundOff !== 0 && <div><dt>Round off</dt><dd className="fig">{k.roundOff > 0 ? '+' : ''}{inr(k.roundOff)}</dd></div>}
          <div className="sheet__grand"><dt>Total</dt><dd className="fig">&#8377;{inr(k.grand)}</dd></div>
        </dl>
      </div>

      {hasLines && <p className="sheet__words"><span className="sheet__strong">In words</span> {amountInWords(k.grand)}</p>}

      <footer className="sheet__foot">
        {biz.showBank && (biz.bank?.account || biz.upi || biz.upiQr) && (
          <div className="sheet__pay">
            {biz.upiQr && <img src={biz.upiQr} alt="UPI QR code for payment" width="72" height="72" />}
            <div>
              <h3>Pay to</h3>
              {biz.bank.holder && <p>{biz.bank.holder}</p>}
              {biz.bank.account && <p>{biz.bank.bank} account <span className="fig">{biz.bank.account}</span></p>}
              {biz.bank.ifsc && <p>IFSC <span className="fig">{biz.bank.ifsc}</span></p>}
              {biz.upi && <p>UPI <span className="fig">{biz.upi}</span></p>}
            </div>
          </div>
        )}
        <p className="sheet__sign">For {biz.name || 'your shop'}</p>
      </footer>
    </article>
  )
}
