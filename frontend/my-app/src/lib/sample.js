import { calcInvoice, uid, invoiceNumber, fyOf } from './gst'

const CHARS = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'
function withCheck(body14) {
  let sum = 0
  for (let i = 0; i < 14; i++) { const v = CHARS.indexOf(body14[i]) * (i % 2 === 0 ? 1 : 2); sum += Math.floor(v / 36) + (v % 36) }
  return body14 + CHARS[(36 - (sum % 36)) % 36]
}
const gstin = (state, pan, n = 1) => withCheck(`${state}${pan}${n}Z`)

const iso = (daysAgo) => { const d = new Date(); d.setDate(d.getDate() - daysAgo); return d.toISOString().slice(0, 10) }

/** Clearly labelled sample records so every screen can be seen full. Removed from Settings. */
export function sampleSet(biz) {
  const products = [
    { name: 'Interior emulsion, bright white', brand: 'House brand', hsn: '3209', unit: 'Litre', pack: '20', price: 4850, gst: 18, shade: 'White 101' },
    { name: 'Interior emulsion, warm ivory', brand: 'House brand', hsn: '3209', unit: 'Litre', pack: '10', price: 2640, gst: 18, shade: 'Ivory 214' },
    { name: 'Exterior weatherproof', brand: 'House brand', hsn: '3209', unit: 'Litre', pack: '20', price: 6120, gst: 18, shade: 'Sand 330' },
    { name: 'Wall putty', brand: 'House brand', hsn: '3214', unit: 'Kg', pack: '40', price: 1180, gst: 18, shade: '' },
    { name: 'Wood primer, pink', brand: 'House brand', hsn: '3208', unit: 'Litre', pack: '4', price: 940, gst: 18, shade: '' },
    { name: 'Synthetic enamel, gloss black', brand: 'House brand', hsn: '3208', unit: 'Litre', pack: '1', price: 465, gst: 18, shade: 'Black 900' },
    { name: 'Thinner', brand: 'House brand', hsn: '3814', unit: 'Litre', pack: '5', price: 520, gst: 18, shade: '' },
  ].map((p) => ({ ...p, id: uid('prd'), sample: true }))

  const customers = [
    { legalName: 'Shree Ganesh Hardware and Paints', tradeName: 'Ganesh Paints', state: '22', pan: 'AAKFS1234', phone: '9800000001', address: 'Main Road, Supela, Bhilai, Chhattisgarh 490023' },
    { legalName: 'Maa Durga Traders', tradeName: 'Durga Colour House', state: '22', pan: 'BCDPT4821', phone: '9800000002', address: 'Station Road, Durg, Chhattisgarh 491001' },
    { legalName: 'Krishna Building Materials', tradeName: 'Krishna Paints', state: '27', pan: 'CDEPK9376', phone: '9800000003', address: 'Wardha Road, Nagpur, Maharashtra 440015' },
    { legalName: 'Om Sai Colour Centre', tradeName: 'Om Sai', state: '22', pan: 'DEFPO5517', phone: '9800000004', address: 'Civic Centre, Bhilai, Chhattisgarh 490006' },
  ].map((c, i) => ({
    id: uid('cus'), legalName: c.legalName, tradeName: c.tradeName, gstin: gstin(c.state, c.pan + 'A', i + 1),
    address: c.address, stateCode: c.state, phone: c.phone, sample: true,
  }))

  const P = (i) => products[i]
  const item = (p, qty, discount = 0) => ({ productId: p.id, name: p.name, hsn: p.hsn, unit: p.unit, pack: p.pack, qty, rate: p.price, discount, gst: p.gst })
  const plan = [
    { c: 0, ago: 52, items: [item(P(0), 6, 5), item(P(3), 10)], pay: 'full' },
    { c: 1, ago: 44, items: [item(P(2), 4, 4), item(P(4), 8)], pay: 'full' },
    { c: 2, ago: 33, items: [item(P(0), 10, 6), item(P(1), 5, 6), item(P(6), 12)], pay: 'part' },
    { c: 3, ago: 21, items: [item(P(5), 24), item(P(4), 12), item(P(6), 6)], pay: 'none' },
    { c: 0, ago: 12, items: [item(P(1), 8, 5), item(P(3), 20)], pay: 'part' },
    { c: 1, ago: 5, items: [item(P(2), 6, 4), item(P(0), 3, 4)], pay: 'none' },
    { c: 3, ago: 1, items: [item(P(3), 30), item(P(1), 4)], pay: 'full' },
    { c: 0, ago: 0, items: [item(P(0), 2), item(P(5), 10)], pay: 'full' },
  ]
  let n = biz.next
  const invoices = plan.map((p) => {
    const customer = customers[p.c]
    const calc = calcInvoice({ items: p.items, mode: 'gst', bizState: biz.stateCode, custState: customer.stateCode })
    const date = iso(p.ago)
    const amount = p.pay === 'full' ? calc.grand : p.pay === 'part' ? Math.round(calc.grand * 0.4) : 0
    return {
      id: uid('inv'), number: invoiceNumber(`${fyOf(date)}/`, n++), date, mode: 'gst', customer, vehicle: '', items: p.items, calc,
      payments: amount ? [{ date, amount, mode: p.pay === 'full' ? 'UPI' : 'Cash' }] : [], createdAt: `${date}T10:00:00.000Z`, sample: true,
    }
  }).reverse()
  return { products, customers, invoices, next: n }
}
