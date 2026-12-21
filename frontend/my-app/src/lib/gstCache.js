// Encrypted, on-device copy of the GST details the user needs: their customers' GSTINs plus anything they looked up.
// - Each record is encrypted with AES-GCM and bound to its GSTIN, so records cannot be swapped around.
// - The key is a non-extractable WebCrypto key kept in IndexedDB: scripts and copied storage files cannot read the key bytes.
// - Every function fails soft (returns null/false): if IndexedDB or WebCrypto is unavailable the app just asks the server.
import { api } from './api'

const te = new TextEncoder()
const td = new TextDecoder()
let dbp

// An earlier build kept a copy of the whole directory in 'rangbill-gst'. Drop it; this build only keeps the user's own GSTINs.
try { indexedDB.deleteDatabase('rangbill-gst') } catch { /* no IndexedDB */ }

const db = () => (dbp ||= new Promise((res, rej) => {
  const r = indexedDB.open('rangbill-gst2', 1)
  r.onupgradeneeded = () => { for (const s of ['keys', 'gst', 'meta']) r.result.createObjectStore(s) }
  r.onsuccess = () => res(r.result)
  r.onerror = () => rej(r.error)
}))

const run = async (store, mode, fn) => {
  const d = await db()
  return new Promise((res, rej) => {
    const t = d.transaction(store, mode)
    const out = fn(t.objectStore(store))
    t.oncomplete = () => res(out?.result)
    t.onerror = t.onabort = () => rej(t.error)
  })
}
const get = (store, k) => run(store, 'readonly', (s) => s.get(k))
const put = (store, k, v) => run(store, 'readwrite', (s) => s.put(v, k))

async function key() {
  let k = await get('keys', 'k')
  if (!k) {
    k = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt'])
    await put('keys', 'k', k)
  }
  return k
}

async function seal(k, gstin, rec) {
  const iv = crypto.getRandomValues(new Uint8Array(12))
  const data = await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: te.encode(gstin) }, k, te.encode(JSON.stringify(rec)))
  return { iv, data }
}

const KEEP = ['legalName', 'tradeName', 'address', 'stateCode', 'status', 'expiresAt']
const clean = (r) => Object.fromEntries(KEEP.map((f) => [f, r[f] || '']))

export async function localGst(gstin) {
  try {
    const row = await get('gst', gstin)
    if (!row) return null
    const k = await key()
    const plain = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: row.iv, additionalData: te.encode(gstin) }, k, row.data)
    const rec = JSON.parse(td.decode(plain))
    // Past the server's freshness window: act as a miss so the server re-checks the provider; the new copy comes back to us.
    if (rec.expiresAt && Date.parse(rec.expiresAt) < Date.now()) return null
    return { gstin, ...rec }
  } catch { return null } // unreadable or tampered record = cache miss
}

async function saveMany(recs) {
  const k = await key()
  const sealed = await Promise.all(recs.map(async (r) => [r.gstin, await seal(k, r.gstin, clean(r))]))
  const d = await db()
  await new Promise((res, rej) => {
    const t = d.transaction('gst', 'readwrite')
    for (const [g, v] of sealed) t.objectStore('gst').put(v, g)
    t.oncomplete = res; t.onerror = t.onabort = () => rej(t.error)
  })
}

export const saveLocalGst = (rec) => saveMany([rec]).catch(() => {})

const registered = new Set()
/** Tell the server which GSTINs this account's customers use, so those rows are included in the download. Returns how many were new. */
export async function watchGstins(list) {
  const fresh = [...new Set(list.map((g) => String(g || '').trim().toUpperCase()).filter((g) => g.length === 15))].filter((g) => !registered.has(g))
  let added = 0
  for (let i = 0; i < fresh.length; i += 500) {
    const chunk = fresh.slice(i, i + 500)
    added += (await api('/gst/watch/', { method: 'POST', body: { gstins: chunk } })).added
    chunk.forEach((g) => registered.add(g))
  }
  return added
}

let running
/** Download this account's GSTINs that are new or refreshed since last time (500 at a time). */
export function syncGstDirectory() {
  return (running ||= (async () => {
    try {
      let cur = await get('meta', 'cursor')
      for (;;) {
        const q = cur ? `&since=${encodeURIComponent(cur.since)}&after=${cur.after}` : ''
        const page = await api(`/gst/directory/?limit=500${q}`)
        if (page.results.length) await saveMany(page.results)
        if (page.next) { cur = page.next; await put('meta', 'cursor', cur) }
        if (!page.more) break
      }
      return true
    } catch { return false } finally { running = undefined }
  })())
}