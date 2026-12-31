// One example bill per page. Totals are calculated here, so the arithmetic always adds up.
const money = (n) => n.toLocaleString('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const row = (a, b, cls = '') => `<p${cls ? ` class="${cls}"` : ''}><span>${a}</span><span>${b}</span></p>`

// items: [name, amount]. tax: 'split' (CGST + SGST), 'igst' or 'none'. style: 'sheet', 'a4' or 'thermal'.
function bill({ style = 'sheet', theme = '', no, items, tax = 'split', discount = 0, paid, stamp, meta, mark }) {
  const gross = items.reduce((a, [, v]) => a + v, 0)
  const taxable = gross - (gross * discount) / 100
  const gst = tax === 'none' ? 0 : taxable * 0.18
  const total = Math.round(taxable + gst)
  const title = tax === 'none' ? 'Bill' : 'Tax invoice'
  const lines = [
    ...items.map(([n, v]) => row(n, money(v))),
    discount ? row(`Discount ${discount}%`, `-${money(gross - taxable)}`, 'sub') : '',
    tax === 'split' ? row('CGST 9%', money(gst / 2), 'sub') + row('SGST 9%', money(gst / 2), 'sub') : '',
    tax === 'igst' ? row('IGST 18%', money(gst), 'sub') : '',
    row('Total', `₹${money(total)}`, 'total'),
    paid != null ? row('Paid', money(paid), 'sub') + row('Balance due', `₹${money(total - paid)}`, 'due') : '',
  ].join('')
  return `<div class="bill bill--${style}${theme ? ` t-${theme}` : ''}" role="img" aria-label="Example ${title.toLowerCase()}, total ₹${money(total)}">
<div class="billhead"><strong>${title}</strong><span>No. ${no}</span></div>
${meta ? `<p class="meta">${meta}</p>` : ''}<div class="billbody">${mark ? `<p class="mark">${mark}</p>` : ''}${lines}</div>${stamp ? '<span class="stamp">Paid</span>' : ''}</div>`
}

export const BILLS = {
  '/features/': bill({ no: '0042', items: [['Ceiling fan × 2', 3200], ['Wall primer 10 L', 1100]] }),
  '/gst-billing-software/': bill({ style: 'a4', theme: 'green', no: '0108', meta: 'Place of supply: 22 Chhattisgarh', items: [['LED panel light × 10', 2500], ['Modular switch × 40', 1800]] }),
  '/industries/': bill({ no: '0215', tax: 'igst', meta: 'Sale to another state', items: [['Water pump × 1', 5400], ['Pipe fitting × 25', 1250]] }),
  '/industries/retail/': bill({ style: 'thermal', no: '0563', stamp: false, meta: 'Counter sale · UPI', items: [['Kettle × 1', 850], ['Extension board × 2', 700]] }),
  '/industries/distributors/': bill({ style: 'a4', theme: 'navy', no: '1204', tax: 'igst', meta: 'Vehicle CG 07 XX 0000', items: [['Cable coil × 20', 24000], ['Switch carton × 6', 10800]] }),
  '/industries/hardware-stores/': bill({ style: 'a4', theme: 'graphite', no: '0377', discount: 5, meta: 'Contractor account', items: [['Wire nails 25 kg', 2000], ['Door hinge × 48', 1440], ['Tile adhesive × 4', 1560]] }),
  '/industries/paint-shops/': bill({ style: 'a4', theme: 'maroon', no: '0089', meta: 'Shade: bright white', items: [['Interior emulsion 20 L', 3200], ['Wall putty 40 kg', 900]] }),
  '/faq/': bill({ no: '0301', stamp: true, meta: 'Paid in cash', items: [['Table fan × 1', 1600], ['Bulb × 6', 540]] }),
  '/about/': bill({ style: 'a4', theme: 'teal', no: '0001', meta: 'Your first bill', items: [['Sample item × 1', 1000]] }),
  '/blog/': bill({ style: 'thermal', no: '0047', tax: 'none', meta: 'Shop without GST', items: [['Notebook × 12', 480], ['Pen box × 2', 200]] }),
  '/blog/what-is-gst-billing-software/': bill({ style: 'a4', theme: 'blue', no: '0150', meta: 'HSN, rate and tax worked out', items: [['Mixer grinder × 1', 2800], ['Iron × 2', 1500]] }),
  '/blog/gst-invoice-vs-regular-invoice/': `<div class="pair">${bill({ style: 'a4', theme: 'green', no: '0012', items: [['Chair × 4', 2000]] })}${bill({ style: 'thermal', no: '0012', tax: 'none', items: [['Chair × 4', 2000]] })}</div>`,
  '/blog/choose-billing-software-small-business-india/': bill({ no: '0264', paid: 2000, meta: 'Part payment recorded', items: [['Office table × 1', 3500], ['Shelf × 2', 1800]] }),
  '/blog/common-billing-mistakes-small-businesses/': bill({ no: '0099', tax: 'igst', mark: 'Check: buyer’s state decides the tax', meta: 'Buyer state: 27 Maharashtra', items: [['Motor × 1', 4200]] }),
}
