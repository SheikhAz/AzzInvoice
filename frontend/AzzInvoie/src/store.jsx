import { createContext, useContext, useEffect, useState, useReducer, useRef, useCallback, useMemo } from 'react'
import { calcInvoice, invoiceNumber, uid, paidOf, dueOf, todayISO, fyOf } from './lib/gst'
import { configureApi, authApi, bizApi } from './lib/api'
import { syncGstDirectory, watchGstins } from './lib/gstCache'
import { DEVICE_ID, isMine } from './lib/device'
import { runSync, fingerprint, recordKey, KINDS } from './lib/sync'

const KEY = 'rangbill.v1'
const empty = () => ({ v: 1, onboarded: false, account: null, token: null, signedIn: false, activeBiz: null, businesses: [], data: {} })
const emptyData = () => ({ customers: [], products: [], invoices: [] })

export const defaultBiz = () => ({
  id: uid('biz'), name: '', owner: '', gstin: '', nonGst: false, address: '', stateCode: '', phone: '',
  bank: { holder: '', account: '', ifsc: '', bank: '' }, upi: '', upiQr: '',
  prefix: `${fyOf(todayISO())}/`, next: 1, paper: 'a4', showBank: true,
})

// Invoices saved before sync existed were all made in this browser.
const stamp = (state) => ({ ...state, data: Object.fromEntries(Object.entries(state.data || {}).map(([b, d]) => [b, { ...d, invoices: (d.invoices || []).map((i) => (i.deviceId ? i : { ...i, deviceId: DEVICE_ID })) }])) })

// Merge what the server sent. A record changed here and not yet uploaded is left alone.
function applyPulled(s, { records, cursor, businesses: remote }) {
  const pushed = { ...(s.sync?.pushed || {}) }
  const data = { ...s.data }
  const known = new Set(s.businesses.map((b) => b.id))
  const added = remote.filter((b) => !known.has(b.id))
  let businesses = added.length ? [...s.businesses, ...added] : s.businesses
  const touched = new Set(added.map((b) => b.id))
  for (const r of records) {
    const name = KINDS[r.kind]
    if (!name) continue
    const lists = data[r.biz] || emptyData()
    const list = lists[name]
    const key = recordKey(r.biz, r.kind, r.id)
    const local = list.find((x) => x.id === r.id)
    const dirty = local ? pushed[key] !== fingerprint(local) : !!pushed[key]
    if (local?.sample || (dirty && (local || !r.deleted))) continue
    if (r.deleted) {
      delete pushed[key]
      if (local) { data[r.biz] = { ...lists, [name]: list.filter((x) => x.id !== r.id) }; touched.add(r.biz) }
      continue
    }
    pushed[key] = fingerprint(r.data)
    if (local && pushed[key] === fingerprint(local)) continue
    touched.add(r.biz)
    data[r.biz] = { ...lists, [name]: local ? list.map((x) => (x.id === r.id ? r.data : x)) : [...list, r.data] }
    // Bill numbers used on another device move this device's counter forward.
    if (r.kind === 'invoice' && !local) {
      businesses = businesses.map((b) => {
        if (b.id !== r.biz || !r.data.number?.startsWith(b.prefix)) return b
        const n = parseInt(r.data.number.slice(b.prefix.length), 10)
        return n >= b.next ? { ...b, next: n + 1 } : b
      })
    }
  }
  for (const id of touched) {
    const d = data[id] || emptyData()
    data[id] = { ...d, invoices: [...d.invoices].sort((x, y) => (y.date + y.createdAt).localeCompare(x.date + x.createdAt)) }
  }
  const activeBiz = s.activeBiz || businesses[0]?.id || null
  return { ...s, data: touched.size ? data : s.data, businesses, activeBiz, sync: { pushed, cursor } }
}

function reducer(s, a) {
  const biz = s.activeBiz
  const d = (patch) => ({ ...s, data: { ...s.data, [biz]: { ...(s.data[biz] || emptyData()), ...patch } } })
  const cur = s.data[biz] || emptyData()
  switch (a.type) {
    case 'load': return { ...s, ...stamp(a.state), status: 'ready' }
    case 'fail': return { ...s, status: 'error', error: a.error }
    case 'replace': return { ...stamp(a.state), account: s.account, token: s.token, signedIn: s.signedIn, sync: undefined, status: 'ready' }
    case 'pushed': {
      if (a.account !== s.account?.login) return s
      const pushed = { ...(s.sync?.pushed || {}) }
      for (const [key, mark] of a.marks) { if (mark) pushed[key] = mark; else delete pushed[key] }
      return { ...s, sync: { ...s.sync, pushed } }
    }
    case 'pulled': return a.account === s.account?.login && s.signedIn ? applyPulled(s, a) : s
    case 'onboarded': return { ...s, onboarded: true }
    // a.account = { login }, a.token from the server. A different person on a shared device never sees the previous shop's data.
    case 'signin': {
      const other = s.account && s.account.login !== a.account.login
      const base = other ? { ...empty(), onboarded: true, status: s.status } : s
      // Shops saved on the server win; shops that only exist on this device stay and get uploaded by the sync effect.
      const remote = a.businesses || []
      const ids = new Set(remote.map((b) => b.id))
      const businesses = [...remote, ...base.businesses.filter((b) => !ids.has(b.id))]
      const data = { ...base.data }
      for (const b of businesses) data[b.id] = data[b.id] || emptyData()
      return { ...base, account: a.account, token: a.token, signedIn: true, businesses, data, activeBiz: businesses.some((b) => b.id === base.activeBiz) ? base.activeBiz : businesses[0]?.id || null }
    }
    case 'logout': return { ...s, signedIn: false, token: null }
    case 'saveBiz': {
      const exists = s.businesses.some((b) => b.id === a.biz.id)
      const businesses = exists ? s.businesses.map((b) => (b.id === a.biz.id ? a.biz : b)) : [...s.businesses, a.biz]
      return { ...s, businesses, activeBiz: a.activate || !s.activeBiz ? a.biz.id : s.activeBiz, data: { ...s.data, [a.biz.id]: s.data[a.biz.id] || emptyData() } }
    }
    case 'switchBiz': return { ...s, activeBiz: a.id }
    case 'saveCustomer': {
      const list = cur.customers.some((c) => c.id === a.customer.id) ? cur.customers.map((c) => (c.id === a.customer.id ? a.customer : c)) : [a.customer, ...cur.customers]
      return d({ customers: list })
    }
    case 'deleteCustomer': return d({ customers: cur.customers.filter((c) => c.id !== a.id) })
    case 'restoreCustomer': return d({ customers: [a.customer, ...cur.customers] })
    case 'saveProduct': {
      const list = cur.products.some((p) => p.id === a.product.id) ? cur.products.map((p) => (p.id === a.product.id ? a.product : p)) : [a.product, ...cur.products]
      return d({ products: list })
    }
    case 'deleteProduct': return d({ products: cur.products.filter((p) => p.id !== a.id) })
    case 'restoreProduct': return d({ products: [a.product, ...cur.products] })
    case 'saveInvoice': {
      const isNew = !cur.invoices.some((i) => i.id === a.invoice.id)
      let businesses = s.businesses
      if (isNew && a.bump) businesses = s.businesses.map((b) => (b.id === biz ? { ...b, next: b.next + 1 } : b))
      let customers = cur.customers
      if (a.customer) customers = customers.some((c) => c.id === a.customer.id) ? customers.map((c) => (c.id === a.customer.id ? a.customer : c)) : [a.customer, ...customers]
      const old = cur.invoices.find((i) => i.id === a.invoice.id)
      if (old && !isMine(old)) return s
      const invoice = { ...a.invoice, deviceId: old?.deviceId || DEVICE_ID }
      const invoices = isNew ? [invoice, ...cur.invoices] : cur.invoices.map((i) => (i.id === invoice.id ? invoice : i))
      return { ...d({ invoices, customers }), businesses }
    }
    case 'deleteInvoice': return d({ invoices: cur.invoices.filter((i) => i.id !== a.id || !isMine(i)) })
    case 'restoreInvoice': return d({ invoices: [a.invoice, ...cur.invoices].sort((x, y) => (y.date + y.createdAt).localeCompare(x.date + x.createdAt)) })
    case 'markPaid': {
      return d({ invoices: cur.invoices.map((i) => (i.id === a.id && isMine(i) ? { ...i, payments: [...i.payments, { date: todayISO(), amount: dueOf(i), mode: a.mode || 'Cash' }] } : i)) })
    }
    case 'recordPayment': {
      let left = a.amount
      const mine = cur.invoices.filter((i) => i.customer.id === a.customerId && isMine(i) && dueOf(i) > 0).sort((x, y) => x.date.localeCompare(y.date))
      const apply = new Map()
      for (const inv of mine) { if (left <= 0) break; const take = Math.min(left, dueOf(inv)); apply.set(inv.id, take); left = Math.round((left - take) * 100) / 100 }
      return d({ invoices: cur.invoices.map((i) => (apply.has(i.id) ? { ...i, payments: [...i.payments, { date: a.date || todayISO(), amount: apply.get(i.id), mode: a.mode }] } : i)) })
    }
    case 'seed': return { ...s, data: { ...s.data, [biz]: { customers: a.customers, products: a.products, invoices: a.invoices } }, businesses: s.businesses.map((b) => (b.id === biz ? { ...b, next: Math.max(b.next, a.next) } : b)) }
    default: return s
  }
}

const Ctx = createContext(null)

export function StoreProvider({ children }) {
  const [state, dispatch] = useReducer(reducer, { ...empty(), status: 'loading' })
  const loaded = useRef(false)
  const tokenRef = useRef(null)
  tokenRef.current = state.token
  useEffect(() => { configureApi({ getToken: () => tokenRef.current, onUnauthorized: () => dispatch({ type: 'logout' }) }) }, [])
  useEffect(() => {
    if (state.status !== 'ready' || !state.signedIn || !state.token) return
    authApi.me().catch(() => {})
  }, [state.status])
  const gstStarted = useRef(false)
  useEffect(() => {
    if (state.status !== 'ready' || !state.signedIn || !state.token) return
    const list = Object.values(state.data).flatMap((d) => (d.customers || []).map((c) => c.gstin)).filter(Boolean)
    watchGstins(list)
      .then((added) => { if (added > 0 || !gstStarted.current) { gstStarted.current = true; return syncGstDirectory() } })
      .catch(() => {})
  }, [state.status, state.signedIn, state.token, state.data])
  useEffect(() => {
    try {
      const raw = localStorage.getItem(KEY)
      dispatch({ type: 'load', state: raw ? { ...empty(), ...JSON.parse(raw) } : empty() })
    } catch (e) {
      dispatch({ type: 'fail', error: e.message })
    }
    loaded.current = true
  }, [])

  useEffect(() => {
    if (!loaded.current || state.status !== 'ready') return
    try {
      const { status, error, ...persist } = state
      localStorage.setItem(KEY, JSON.stringify(persist))
    } catch { /* storage full or blocked: the app keeps working in memory */ }
  }, [state])
  const synced = useRef(new Map())
  useEffect(() => {
    if (state.status !== 'ready' || !state.signedIn || !state.token) return
    for (const b of state.businesses) {
      const snap = JSON.stringify(b)
      if (synced.current.get(b.id) === snap) continue
      bizApi.save(b).then(() => synced.current.set(b.id, snap)).catch(() => {})
    }
  }, [state.status, state.signedIn, state.token, state.businesses])
  // Sync after changes, when the app comes back to the front or online, and every 5 minutes.
  const latest = useRef(state)
  latest.current = state
  const syncing = useRef(false)
  const again = useRef(false)
  const lastRun = useRef(0)
  const [syncInfo, setSyncInfo] = useState({ at: null, error: '' })
  const syncNow = useCallback(async () => {
    const st = latest.current
    if (st.status !== 'ready' || !st.signedIn || !st.token) return
    if (syncing.current) { again.current = true; return } // a change made mid-sync goes right after
    syncing.current = true
    lastRun.current = Date.now()
    try {
      await runSync({ state: st, token: st.token, dispatch })
      setSyncInfo({ at: Date.now(), error: '' })
    } catch (e) {
      setSyncInfo((x) => ({ ...x, error: `${e.message}${e.status ? ` (${e.status})` : ''}` }))
    }
    syncing.current = false
    if (again.current) { again.current = false; setTimeout(syncNow, 500) }
  }, [])
  useEffect(() => {
    const t = setTimeout(syncNow, 1500)
    return () => clearTimeout(t)
  }, [state.status, state.signedIn, state.token, state.data, syncNow])
  useEffect(() => {
    const onShow = () => { if (document.visibilityState === 'visible' && Date.now() - lastRun.current > 60000) syncNow() }
    window.addEventListener('online', syncNow)
    document.addEventListener('visibilitychange', onShow)
    const timer = setInterval(onShow, 5 * 60000)
    return () => { window.removeEventListener('online', syncNow); document.removeEventListener('visibilitychange', onShow); clearInterval(timer) }
  }, [syncNow])
  const business = state.businesses.find((b) => b.id === state.activeBiz) || null
  const data = (state.activeBiz && state.data[state.activeBiz]) || emptyData()
  const value = useMemo(() => ({ state, dispatch, business, data, syncInfo, syncNow }), [state, business, data, syncInfo, syncNow])
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>
}

export const useStore = () => useContext(Ctx)

export function useCustomerDue() {
  const { data } = useStore()
  return useCallback((cid) => data.invoices.filter((i) => i.customer.id === cid).reduce((a, i) => a + dueOf(i), 0), [data.invoices])
}

export function buildInvoice({ biz, draft, number, id, customer }) {
  const calc = calcInvoice({ items: draft.items, mode: draft.mode, bizState: biz.stateCode, custState: customer.stateCode, registered: !biz.nonGst })
  return {
    id: id || uid('inv'), number, date: draft.date, mode: draft.mode, customer, vehicle: draft.vehicle,
    items: draft.items, calc, payments: draft.payments || [], createdAt: new Date().toISOString(),
  }
}
export const nextNumber = (biz) => invoiceNumber(biz.prefix, biz.next)
export { paidOf, dueOf }