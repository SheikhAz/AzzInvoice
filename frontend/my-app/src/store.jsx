import { createContext, useContext, useEffect, useReducer, useRef, useCallback, useMemo } from 'react'
import { calcInvoice, invoiceNumber, uid, paidOf, dueOf, todayISO, fyOf } from './lib/gst'

const KEY = 'rangbill.v1'
const empty = () => ({ v: 1, onboarded: false, account: null, signedIn: false, activeBiz: null, businesses: [], data: {} })
const emptyData = () => ({ customers: [], products: [], invoices: [] })

export const defaultBiz = () => ({
  id: uid('biz'), name: '', owner: '', gstin: '', nonGst: false, address: '', stateCode: '', phone: '',
  bank: { holder: '', account: '', ifsc: '', bank: '' }, upi: '', upiQr: '',
  prefix: `${fyOf(todayISO())}/`, next: 1, paper: 'a4', showBank: true,
})

function reducer(s, a) {
  const biz = s.activeBiz
  const d = (patch) => ({ ...s, data: { ...s.data, [biz]: { ...(s.data[biz] || emptyData()), ...patch } } })
  const cur = s.data[biz] || emptyData()
  switch (a.type) {
    case 'load': return { ...s, ...a.state, status: 'ready' }
    case 'fail': return { ...s, status: 'error', error: a.error }
    case 'replace': return { ...a.state, status: 'ready' }
    case 'onboarded': return { ...s, onboarded: true }
    case 'signup': return { ...s, account: a.account, signedIn: true }
    case 'signin': return { ...s, signedIn: true }
    case 'logout': return { ...s, signedIn: false }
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
      const invoices = isNew ? [a.invoice, ...cur.invoices] : cur.invoices.map((i) => (i.id === a.invoice.id ? a.invoice : i))
      return { ...d({ invoices, customers }), businesses }
    }
    case 'deleteInvoice': return d({ invoices: cur.invoices.filter((i) => i.id !== a.id) })
    case 'restoreInvoice': return d({ invoices: [a.invoice, ...cur.invoices].sort((x, y) => (y.date + y.createdAt).localeCompare(x.date + x.createdAt)) })
    case 'markPaid': {
      return d({ invoices: cur.invoices.map((i) => (i.id === a.id ? { ...i, payments: [...i.payments, { date: todayISO(), amount: dueOf(i), mode: a.mode || 'Cash' }] } : i)) })
    }
    case 'recordPayment': {
      let left = a.amount
      const mine = cur.invoices.filter((i) => i.customer.id === a.customerId && dueOf(i) > 0).sort((x, y) => x.date.localeCompare(y.date))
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

  const business = state.businesses.find((b) => b.id === state.activeBiz) || null
  const data = (state.activeBiz && state.data[state.activeBiz]) || emptyData()
  const value = useMemo(() => ({ state, dispatch, business, data }), [state, business, data])
  return <Ctx.Provider value={value}>{children}</Ctx.Provider>
}

export const useStore = () => useContext(Ctx)

export function useCustomerDue() {
  const { data } = useStore()
  return useCallback((cid) => data.invoices.filter((i) => i.customer.id === cid).reduce((a, i) => a + dueOf(i), 0), [data.invoices])
}

export function buildInvoice({ biz, draft, number, id, customer }) {
  const calc = calcInvoice({ items: draft.items, mode: draft.mode, bizState: biz.stateCode, custState: customer.stateCode })
  return {
    id: id || uid('inv'), number, date: draft.date, mode: draft.mode, customer, vehicle: draft.vehicle,
    items: draft.items, calc, payments: draft.payments || [], createdAt: new Date().toISOString(),
  }
}
export const nextNumber = (biz) => invoiceNumber(biz.prefix, biz.next)
export { paidOf, dueOf }
