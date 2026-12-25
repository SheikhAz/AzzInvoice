// Keeps this account's customers, products and invoices the same on every device.
import { api } from './api'
import { DEVICE_ID, isMine } from './device'

export const KINDS = { customer: 'customers', product: 'products', invoice: 'invoices' }

// Key order must not matter: the database may hand objects back with keys reordered.
const stable = (v) => Array.isArray(v) ? `[${v.map(stable)}]`
  : v && typeof v === 'object' ? `{${Object.keys(v).sort().filter((k) => v[k] !== undefined).map((k) => `${JSON.stringify(k)}:${stable(v[k])}`)}}`
  : JSON.stringify(v) ?? 'null'

export const fingerprint = (v) => {
  const s = stable(v)
  let h = 2166136261
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619)
  return `${s.length}.${h >>> 0}`
}
export const recordKey = (biz, kind, id) => `${biz}|${kind}|${id}`

/** Local records the server has not seen yet, including deletions. */
export function pendingChanges(data, pushed) {
  const changes = []
  const present = new Set()
  for (const [biz, lists] of Object.entries(data)) {
    for (const [kind, name] of Object.entries(KINDS)) {
      for (const rec of lists[name] || []) {
        const key = recordKey(biz, kind, rec.id)
        present.add(key)
        if (rec.sample || (kind === 'invoice' && !isMine(rec))) continue
        const mark = fingerprint(rec)
        if (pushed[key] !== mark) changes.push({ key, mark, biz, kind, id: rec.id, data: rec })
      }
    }
  }
  for (const key of Object.keys(pushed)) {
    if (present.has(key)) continue
    const [biz, kind, id] = key.split('|')
    changes.push({ key, mark: null, biz, kind, id, deleted: true })
  }
  return changes
}

// The shop list is large (QR image), so it is not downloaded on every sync.
const SHOPS_EVERY = 10 * 60_000
let shops = { account: null, at: 0 }

export async function runSync({ state, token, dispatch }) {
  const account = state.account.login
  const { pushed = {}, cursor = null } = state.sync || {}
  const changes = pendingChanges(state.data, pushed)
  for (let i = 0; i < changes.length; i += 100) {
    const batch = changes.slice(i, i + 100)
    await api('/sync/', { method: 'POST', token, body: { device: DEVICE_ID, changes: batch.map(({ key, mark, ...c }) => c) } })
    dispatch({ type: 'pushed', account, marks: batch.map((c) => [c.key, c.mark]) })
  }
  const records = []
  let next = cursor, more = true
  for (let offset = 0; more; offset += 500) {
    const res = await api(`/sync/?offset=${offset}${cursor ? `&since=${encodeURIComponent(cursor)}` : ''}`, { token })
    records.push(...res.results)
    next = res.cursor || next
    more = res.more
  }
  let businesses = []
  const unknown = records.some((r) => !r.deleted && !state.businesses.some((b) => b.id === r.biz))
  if (unknown || shops.account !== account || Date.now() - shops.at > SHOPS_EVERY) {
    businesses = await api('/businesses/', { token })
    shops = { account, at: Date.now() }
  }
  dispatch({ type: 'pulled', account, records, cursor: next, businesses })
}