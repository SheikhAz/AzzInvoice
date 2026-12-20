import { useEffect, useState, createElement } from 'react'

// Tiny hash router so filters, tabs and steps live in the URL without a dependency.
const read = () => {
  const raw = window.location.hash.replace(/^#/, '') || '/'
  const [path, qs = ''] = raw.split('?')
  return { path: path || '/', query: Object.fromEntries(new URLSearchParams(qs)) }
}

export function useRoute() {
  const [route, setRoute] = useState(read)
  useEffect(() => {
    const on = () => setRoute(read())
    window.addEventListener('hashchange', on)
    return () => window.removeEventListener('hashchange', on)
  }, [])
  return route
}

export const go = (to, { replace = false } = {}) => {
  if (replace) window.history.replaceState(null, '', `#${to}`)
  else window.location.hash = to
  if (replace) window.dispatchEvent(new HashChangeEvent('hashchange'))
}

export const setQuery = (patch) => {
  const { path, query } = read()
  const next = { ...query, ...patch }
  for (const k of Object.keys(next)) if (next[k] === '' || next[k] == null) delete next[k]
  const qs = new URLSearchParams(next).toString()
  go(qs ? `${path}?${qs}` : path, { replace: true })
}

export function A({ to, children, ...rest }) {
  return createElement('a', { href: `#${to}`, ...rest }, children)
}
