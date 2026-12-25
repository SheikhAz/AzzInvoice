// Quick bill: match what was typed against what is already saved, so nothing is entered (or stored) twice. No UI in here.
import { num, uid } from './gst'

const norm = (v) => String(v || '').trim().replace(/\s+/g, ' ').toLowerCase()

/** True when the two records are clearly the same customer. */
export function sameCustomer(saved, typed) {
  if (saved.gstin && typed.gstin) return saved.gstin === typed.gstin
  if (saved.phone && typed.phone) return saved.phone === typed.phone && norm(saved.legalName) === norm(typed.legalName)
  return norm(saved.legalName) === norm(typed.legalName)
}

/** The record to store: the saved one updated with any newly typed details, or a new one. Blank fields never erase saved ones. */
export function resolveCustomer(typed, saved) {
  const picked = saved.find((c) => c.id === typed.id)
  const match = picked && sameCustomer(picked, typed) ? picked : saved.find((c) => sameCustomer(c, typed))
  const filled = Object.fromEntries(Object.entries(typed).filter(([k, v]) => k !== 'id' && v))
  if (filled.legalName) filled.legalName = filled.legalName.trim()
  // A different capitalisation typed in a hurry should not rename the saved customer.
  if (match && norm(match.legalName) === norm(filled.legalName)) delete filled.legalName
  if (match) return { ...match, ...filled }
  return { tradeName: '', gstin: '', address: '', stateCode: '', phone: '', ...filled, id: uid('cus') }
}

/** The saved product a typed row refers to, if there is no doubt about it. */
export function matchProduct(row, saved) {
  const picked = saved.find((p) => p.id === row.productId)
  if (picked && norm(picked.name) === norm(row.name)) return picked
  const named = saved.filter((p) => norm(p.name) === norm(row.name))
  if (named.length === 1) return named[0]
  // Several packs share this name: only the one with the same price is safe to reuse.
  return named.find((p) => num(p.price) === num(row.rate))
}

/**
 * Turns the typed rows into bill lines plus the products to add or update in the catalog.
 * A non-GST bill has no HSN or GST inputs, so it never changes those on a saved product.
 */
export function resolveItems(rows, saved, gst) {
  const catalog = [...saved]
  const changed = new Map()
  const items = rows.map((row) => {
    const old = matchProduct(row, catalog)
    const tax = gst ? { hsn: row.hsn, gst: num(row.gst) } : {}
    const product = old
      ? { ...old, price: num(row.rate), ...tax, ...(gst && !row.hsn ? { hsn: old.hsn } : {}) }
      : { id: uid('prd'), name: row.name.trim(), brand: '', shade: '', pack: '', unit: row.unit, price: num(row.rate), hsn: '', ...tax }
    if (old) catalog[catalog.indexOf(old)] = product
    else catalog.push(product)
    if (!old || JSON.stringify(old) !== JSON.stringify(product)) changed.set(product.id, product)
    return { productId: product.id, name: product.name, hsn: product.hsn || '', unit: product.unit, pack: product.pack, qty: row.qty, rate: row.rate, discount: '0', gst: gst ? num(row.gst) : 0 }
  })
  return { items, products: [...changed.values()] }
}
