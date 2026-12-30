// Tax engine, GSTIN checks, Indian number formatting. No UI in here.

export const STATES = {
  '01': 'Jammu & Kashmir', '02': 'Himachal Pradesh', '03': 'Punjab', '04': 'Chandigarh', '05': 'Uttarakhand',
  '06': 'Haryana', '07': 'Delhi', '08': 'Rajasthan', '09': 'Uttar Pradesh', '10': 'Bihar', '11': 'Sikkim',
  '12': 'Arunachal Pradesh', '13': 'Nagaland', '14': 'Manipur', '15': 'Mizoram', '16': 'Tripura', '17': 'Meghalaya',
  '18': 'Assam', '19': 'West Bengal', '20': 'Jharkhand', '21': 'Odisha', '22': 'Chhattisgarh', '23': 'Madhya Pradesh',
  '24': 'Gujarat', '26': 'Dadra & Nagar Haveli and Daman & Diu', '27': 'Maharashtra', '29': 'Karnataka', '30': 'Goa',
  '31': 'Lakshadweep', '32': 'Kerala', '33': 'Tamil Nadu', '34': 'Puducherry', '35': 'Andaman & Nicobar Islands',
  '36': 'Telangana', '37': 'Andhra Pradesh', '38': 'Ladakh',
}
export const STATE_LIST = Object.entries(STATES).map(([code, name]) => ({ code, name }))
export const GST_SLABS = [0, 5, 18, 40] // rates in force since 22 Sep 2025
// Dropdown choices. An older product or bill keeps its 12% or 28% visible until someone changes it.
export const slabOptions = (current) => {
  const list = current === '' || current == null || GST_SLABS.includes(Number(current)) ? GST_SLABS : [...GST_SLABS, Number(current)].sort((a, b) => a - b)
  return list.map((g) => ({ value: String(g), label: `${g}%` }))
}
// A line with no rate chosen: a GST invoice assumes 18%, a simple bill adds nothing.
export const rateOf = (item, mode) => (item.gst === '' || item.gst == null ? (mode === 'gst' ? 18 : 0) : num(item.gst))
// True when the bill charges GST, whichever bill type it is.
export const hasTax = (inv) => inv.mode === 'gst' || inv.calc.tax > 0
export const UNITS = ['Litre','ML','Kg', 'Piece', 'Tin', 'Bucket', 'Carton']

const GSTIN_RE = /^[0-9]{2}[A-Z]{5}[0-9]{4}[A-Z][1-9A-Z]Z[0-9A-Z]$/
const CHARS = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ'

export const cleanGstin = (v = '') => v.toUpperCase().replace(/[^0-9A-Z]/g, '').slice(0, 15)

export function checkGstin(raw) {
  const g = cleanGstin(raw)
  if (!g) return { ok: false, reason: 'empty' }
  if (g.length < 15) return { ok: false, reason: 'short', msg: `${15 - g.length} more character${15 - g.length === 1 ? '' : 's'} to go` }
  if (!GSTIN_RE.test(g)) return { ok: false, reason: 'format', msg: 'This is not in GSTIN format' }
  if (!STATES[g.slice(0, 2)]) return { ok: false, reason: 'state', msg: `State code ${g.slice(0, 2)} does not exist` }
  let sum = 0
  for (let i = 0; i < 14; i++) {
    const v = CHARS.indexOf(g[i]) * (i % 2 === 0 ? 1 : 2)
    sum += Math.floor(v / 36) + (v % 36)
  }
  if (CHARS[(36 - (sum % 36)) % 36] !== g[14]) return { ok: false, reason: 'checksum', msg: 'The last character does not match. Check for a typo' }
  return { ok: true, gstin: g, stateCode: g.slice(0, 2), pan: g.slice(2, 12) }
}

const r2 = (n) => Math.round((Number(n) + Number.EPSILON) * 100) / 100
export const num = (v) => { const n = parseFloat(v); return Number.isFinite(n) ? n : 0 }

const nf = new Intl.NumberFormat('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
export const inr = (n) => nf.format(r2(Number(n) || 0))
export const rupee = (n) => `\u20B9${inr(n)}`
export const qtyFmt = (n) => new Intl.NumberFormat('en-IN', { maximumFractionDigits: 3 }).format(Number(n) || 0)

/** Place of supply decides the split: same state is CGST + SGST, different state is IGST. */
export function calcInvoice({ items, mode, bizState, custState, registered = false }) {
  // Only a GST-registered shop may collect tax, on either bill type.
  const gst = mode === 'gst' || registered
  const inter = gst && !!bizState && !!custState && bizState !== custState
  const lines = items.map((it) => {
    const gross = r2(num(it.qty) * num(it.rate))
    const disc = r2((gross * num(it.discount)) / 100)
    const taxable = r2(gross - disc)
    const gstRate = gst ? rateOf(it, mode) : 0
    const tax = r2((taxable * gstRate) / 100)
    const half = r2(tax / 2)
    return { ...it, gross, disc, taxable, gstRate, igst: inter ? tax : 0, cgst: inter ? 0 : half, sgst: inter ? 0 : r2(tax - half), tax, amount: r2(taxable + tax) }
  })
  const sum = (k) => r2(lines.reduce((a, l) => a + l[k], 0))
  const taxable = sum('taxable')
  const tax = sum('tax')
  const total = r2(taxable + tax)
  const grand = Math.round(total)
  const hsnMap = new Map()
  for (const l of lines) {
    const key = `${l.hsn || '-'}|${l.gstRate}`
    const row = hsnMap.get(key) || { hsn: l.hsn || '-', rate: l.gstRate, taxable: 0, cgst: 0, sgst: 0, igst: 0 }
    row.taxable = r2(row.taxable + l.taxable); row.cgst = r2(row.cgst + l.cgst); row.sgst = r2(row.sgst + l.sgst); row.igst = r2(row.igst + l.igst)
    hsnMap.set(key, row)
  }
  return {
    lines, inter, gst,
    gross: sum('gross'), discount: sum('disc'), taxable, cgst: sum('cgst'), sgst: sum('sgst'), igst: sum('igst'), tax,
    total, roundOff: r2(grand - total), grand, hsn: [...hsnMap.values()],
  }
}

const ONES = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine', 'Ten', 'Eleven', 'Twelve', 'Thirteen', 'Fourteen', 'Fifteen', 'Sixteen', 'Seventeen', 'Eighteen', 'Nineteen']
const TENS = ['', '', 'Twenty', 'Thirty', 'Forty', 'Fifty', 'Sixty', 'Seventy', 'Eighty', 'Ninety']
const below100 = (n) => (n < 20 ? ONES[n] : `${TENS[Math.floor(n / 10)]}${n % 10 ? ' ' + ONES[n % 10] : ''}`)
const below1000 = (n) => (n >= 100 ? `${ONES[Math.floor(n / 100)]} Hundred${n % 100 ? ' ' + below100(n % 100) : ''}` : below100(n))

export function amountInWords(amount) {
  const total = Math.round((amount || 0) * 100)
  let rupees = Math.floor(total / 100)
  const paise = total % 100
  if (rupees === 0 && paise === 0) return 'Zero Rupees Only'
  const parts = []
  const crore = Math.floor(rupees / 10000000); rupees %= 10000000
  const lakh = Math.floor(rupees / 100000); rupees %= 100000
  const thousand = Math.floor(rupees / 1000); rupees %= 1000
  if (crore) parts.push(`${below1000(crore)} Crore`)
  if (lakh) parts.push(`${below100(lakh)} Lakh`)
  if (thousand) parts.push(`${below100(thousand)} Thousand`)
  if (rupees) parts.push(below1000(rupees))
  const rs = parts.length ? `${parts.join(' ')} Rupees` : ''
  const ps = paise ? `${rs ? ' and ' : ''}${below100(paise)} Paise` : ''
  return `${rs}${ps} Only`
}

// The date on the user's own clock (toISOString would give yesterday before 5:30 AM in India).
export const todayISO = () => { const d = new Date(); return new Date(d.getTime() - d.getTimezoneOffset() * 60000).toISOString().slice(0, 10) }

/** The payments to store on a bill. Editing a bill keeps the payments already recorded on it. */
export function paymentsFor({ previous = [], amount, date, mode }) {
  if (!(amount > 0)) return []
  const before = r2(previous.reduce((a, p) => a + p.amount, 0))
  // Same money: only the first payment's date or mode was corrected.
  if (previous.length && amount === before) return [{ ...previous[0], date, mode }, ...previous.slice(1)]
  if (previous.length && amount > before) return [...previous, { date, amount: r2(amount - before), mode }]
  return [{ date, amount, mode }]
}
export const fyOf = (iso) => {
  const d = new Date(iso); const y = d.getFullYear() + (d.getMonth() >= 3 ? 0 : -1)
  return `${y}-${String((y + 1) % 100).padStart(2, '0')}`
}
export const fmtDate = (iso) => {
  if (!iso) return ''
  const d = new Date(iso + (iso.length === 10 ? 'T00:00:00' : ''))
  return d.toLocaleDateString('en-IN', { day: '2-digit', month: 'short', year: 'numeric' })
}
export const invoiceNumber = (prefix, n) => `${prefix}${String(n).padStart(3, '0')}`

export const paidOf = (inv) => r2((inv.payments || []).reduce((a, p) => a + p.amount, 0))
export const dueOf = (inv) => r2(Math.max(0, inv.calc.grand - paidOf(inv)))
export const statusOf = (inv) => {
  const paid = paidOf(inv)
  if (paid >= inv.calc.grand && inv.calc.grand > 0) return 'paid'
  return paid > 0 ? 'partial' : 'pending'
}
export const STATUS_LABEL = { paid: 'Paid', partial: 'Partial', pending: 'Pending' }
export const uid = (p = 'id') => `${p}_${Math.random().toString(36).slice(2, 8)}${Date.now().toString(36).slice(-4)}`

export const inr0 = (n) => new Intl.NumberFormat('en-IN', { maximumFractionDigits: 0 }).format(Math.round(n || 0))
