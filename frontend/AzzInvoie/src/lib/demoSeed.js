// Only bundled when built with VITE_DEMO=1 (used to lint and screenshot the signed-in screens).
import { defaultBiz } from '../store'
import { sampleSet } from './sample'

export function seedDemo() {
  const biz = { ...defaultBiz(), id: 'biz_demo', name: 'Shree Rang Distributors', owner: 'Azzy Verma', gstin: '22ABCDE1234F1ZB', stateCode: '22', phone: '9812345678', address: 'Sector 6, Bhilai, Chhattisgarh 490006', bank: { holder: 'Shree Rang Distributors', account: '30012345678', ifsc: 'SBIN0001234', bank: 'State Bank' }, upi: 'shreerang@sbi' }
  const s = sampleSet(biz)
  s.invoices[0].id = 'inv_demo'
  const state = { v: 1, onboarded: true, account: { login: 'demo', hash: 'x' }, signedIn: true, activeBiz: biz.id, businesses: [{ ...biz, next: s.next }], data: { [biz.id]: { customers: s.customers, products: s.products, invoices: s.invoices } } }
  localStorage.setItem('rangbill.v1', JSON.stringify(state))
}
