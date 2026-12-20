import { checkGstin, STATES } from './gst'

/**
 * GSTIN lookup adapter.
 * Set VITE_GST_API_URL to an endpoint that accepts ?gstin=... and answers JSON like
 *   { legalName, tradeName, address, stateCode, status: "Active" | "Cancelled" | "Suspended" }
 * Without it, nothing is invented: the GSTIN is checked offline (format, state, checksum)
 * and only the state code is filled from it.
 */
export async function lookupGstin(raw) {
  const check = checkGstin(raw)
  if (!check.ok) return { ok: false, error: check.msg || 'Enter the 15-character GSTIN' }
  const url = import.meta.env.VITE_GST_API_URL
  if (!url) {
    return { ok: true, connected: false, stateCode: check.stateCode, stateName: STATES[check.stateCode], gstin: check.gstin }
  }
  try {
    const res = await fetch(`${url}${url.includes('?') ? '&' : '?'}gstin=${check.gstin}`)
    if (!res.ok) throw new Error(`Lookup answered ${res.status}`)
    const j = await res.json()
    return { ok: true, connected: true, gstin: check.gstin, stateCode: j.stateCode || check.stateCode, ...j }
  } catch (e) {
    return { ok: false, error: navigator.onLine ? 'The lookup did not answer. Enter the details by hand.' : 'No internet. Enter the details by hand.' }
  }
}

// Local-only account. Swap these two for a server (OTP, real sessions) when there is one.
const enc = new TextEncoder()
export async function hashPassword(login, password) {
  const buf = await crypto.subtle.digest('SHA-256', enc.encode(`rangbill:${login.toLowerCase()}:${password}`))
  return [...new Uint8Array(buf)].map((b) => b.toString(16).padStart(2, '0')).join('')
}

export function download(name, text, type = 'text/csv;charset=utf-8') {
  const blob = new Blob([type.startsWith('text/csv') ? '\uFEFF' + text : text], { type })
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url; a.download = name; a.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export const csvCell = (v) => {
  const s = String(v ?? '')
  return /[",\n]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s
}
export const toCsv = (rows) => rows.map((r) => r.map(csvCell).join(',')).join('\n')

/** One row per invoice per GST rate, the shape most CAs ask for when filing GSTR-1. */
export function gstr1Rows(invoices) {
  const head = ['GSTIN of recipient', 'Receiver name', 'Invoice number', 'Invoice date', 'Invoice value', 'Place of supply', 'Rate %', 'Taxable value', 'IGST', 'CGST', 'SGST']
  const rows = [head]
  for (const inv of invoices.filter((i) => i.mode === 'gst')) {
    const byRate = new Map()
    for (const l of inv.calc.lines) {
      const r = byRate.get(l.gstRate) || { taxable: 0, igst: 0, cgst: 0, sgst: 0 }
      r.taxable += l.taxable; r.igst += l.igst; r.cgst += l.cgst; r.sgst += l.sgst
      byRate.set(l.gstRate, r)
    }
    for (const [rate, r] of byRate) {
      const pos = `${inv.customer.stateCode}-${STATES[inv.customer.stateCode] || ''}`
      rows.push([inv.customer.gstin, inv.customer.legalName, inv.number, inv.date, inv.calc.grand.toFixed(2), pos, rate, r.taxable.toFixed(2), r.igst.toFixed(2), r.cgst.toFixed(2), r.sgst.toFixed(2)])
    }
  }
  return rows
}
