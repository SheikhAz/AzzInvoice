// Thin client for the Django API. The token lives in the store; this module only needs a way to read it.
const BASE = (import.meta.env.VITE_API_URL || '').replace(/\/$/, '')

let getToken = () => null
let onUnauthorized = () => {}
export const configureApi = (cfg) => { getToken = cfg.getToken; onUnauthorized = cfg.onUnauthorized }

export class ApiError extends Error {
  constructor(message, { status = 0, fields = {} } = {}) { super(message); this.status = status; this.fields = fields }
}

// DRF answers { field: ["msg"] } or { detail: "msg" }. Flatten to { field: "msg" }.
const flatten = (body) => {
  const out = {}
  if (body && typeof body === 'object') {
    for (const [k, v] of Object.entries(body)) out[k] = Array.isArray(v) ? v[0] : typeof v === 'string' ? v : ''
  }
  return out
}

export async function api(path, { method = 'GET', body, auth = true, token: given } = {}) {
  const headers = { Accept: 'application/json' }
  if (body) headers['Content-Type'] = 'application/json'
  const token = given || (auth ? getToken() : null)
  if (token) headers.Authorization = `Token ${token}`
  let res
  try {
    res = await fetch(`${BASE}/api${path}`, { method, headers, body: body ? JSON.stringify(body) : undefined })
  } catch {
    throw new ApiError(navigator.onLine ? 'Could not reach the server. Try again in a moment.' : 'No internet. Connect and try again.')
  }
  if (res.status === 204) return null
  const data = await res.json().catch(() => null)
  if (res.ok) return data
  if (res.status === 401 && token) onUnauthorized()
  const fields = flatten(data)
  if (res.status === 429) throw new ApiError('Too many attempts. Wait a minute and try again.', { status: 429 })
  throw new ApiError(fields.detail || fields.non_field_errors || 'Something went wrong. Try again.', { status: res.status, fields })
}

export const authApi = {
  signup: (login, password) => api('/auth/signup/', { method: 'POST', body: { login, password }, auth: false }),
  login: (login, password) => api('/auth/login/', { method: 'POST', body: { login, password }, auth: false }),
  logout: () => api('/auth/logout/', { method: 'POST' }),
  me: () => api('/auth/me/'),
}
export const bizApi = {
  list: (token) => api('/businesses/', { token }),
  save: (biz) => api(`/businesses/${encodeURIComponent(biz.id)}/`, { method: 'PUT', body: biz }),
}