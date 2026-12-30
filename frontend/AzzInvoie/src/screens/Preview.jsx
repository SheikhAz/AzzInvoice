import { useEffect, useState } from 'react'
import { useStore } from '../store'
import { go } from '../lib/router'
import { Button, Empty, PageHead, Segmented, useToast } from '../components/ui'
import { InvoiceSheet } from '../components/InvoiceSheet'
import { buildInvoicePdf, invoiceFileName } from '../lib/pdf'
import { dueOf, rupee, fmtDate, hasTax } from '../lib/gst'
import { isMine } from '../lib/device'

export function Preview({ id }) {
  const { data, business } = useStore()
  const toast = useToast()
  const inv = data.invoices.find((i) => i.id === id)
  const [paper, setPaper] = useState(business.paper || 'a4')
  const [busy, setBusy] = useState('')

  useEffect(() => {
    let el = document.getElementById('page-style')
    if (!el) { el = document.createElement('style'); el.id = 'page-style'; document.head.appendChild(el) }
    el.textContent = paper === 'thermal' ? '@page { size: 80mm auto; margin: 3mm; }' : '@page { size: A4; margin: 10mm; }'
  }, [paper])

  if (!inv) return <Empty title="Invoice not found" action={<Button onClick={() => go('/invoices')}>Back to invoices</Button>}>It may have been deleted.</Empty>

  const mine = isMine(inv)

  const text = () => {
    const due = dueOf(inv)
    return [
      `${hasTax(inv) ? 'Tax invoice' : 'Bill'} ${inv.number} from ${business.name}`,
      `Date ${fmtDate(inv.date)}`,
      `Total ${rupee(inv.calc.grand)}${due > 0 ? `, balance due ${rupee(due)}` : ', paid'}`,
      business.upi && due > 0 ? `Pay by UPI: ${business.upi}` : '',
    ].filter(Boolean).join('\n')
  }

  const makePdf = async () => { const doc = await buildInvoicePdf(inv, business); return { doc, name: invoiceFileName(inv) } }

  const download = async () => {
    setBusy('pdf')
    try { const { doc, name } = await makePdf(); doc.save(name) } catch { toast('The PDF could not be made. Try printing to PDF instead.') }
    setBusy('')
  }

  const share = async () => {
    setBusy('share')
    try {
      const { doc, name } = await makePdf()
      const file = new File([doc.output('blob')], name, { type: 'application/pdf' })
      if (navigator.canShare?.({ files: [file] })) { await navigator.share({ files: [file], text: text() }); setBusy(''); return }
    } catch (e) { if (e?.name === 'AbortError') { setBusy(''); return } }
    const digits = (inv.customer.phone || '').replace(/\D/g, '')
    const to = digits.length === 10 ? `91${digits}` : digits
    window.open(`https://wa.me/${to}?text=${encodeURIComponent(text())}`, '_blank', 'noopener')
    setBusy('')
    toast('WhatsApp opened with the bill summary. Attach the PDF from Download.')
  }

  return (
    <>
      <PageHead title={inv.number} back="/invoices" />
      <div className="previewbar">
        <Segmented showLabel label="Paper" value={paper} onChange={setPaper} options={[{ value: 'a4', label: 'A4' }, { value: 'thermal', label: 'Thermal' }]} />
        {mine && (
          <div className="previewbar__acts">
            <Button variant="ink" icon="share" onClick={share} disabled={busy === 'share'} aria-busy={busy === 'share'}>Share on WhatsApp</Button>
            <Button icon="download" onClick={download} disabled={busy === 'pdf'} aria-busy={busy === 'pdf'}>Download PDF</Button>
            <Button icon="printer" onClick={() => window.print()}>{paper === 'thermal' ? 'Print thermal' : 'Print A4'}</Button>
          </div>
        )}
      </div>
      {!mine && <p className="muted noprint">Created on another device. You can view it here; edit, download and print work only on that device.</p>}
      <div className={mine ? 'print-area sheetwrap' : 'sheetwrap noprint'}><InvoiceSheet inv={inv} biz={business} paper={paper} /></div>
      <div className="previewfoot">
        {mine && <Button icon="edit" onClick={() => go(`/bill/new?edit=${inv.id}`)}>Edit bill</Button>}
        <Button icon="plus" onClick={() => go('/bill/quick')}>Quick bill</Button>
      </div>
    </>
  )
}
