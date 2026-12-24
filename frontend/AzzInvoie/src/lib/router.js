import { useEffect, useState, createElement } from 'react'

// Tiny History API router so filters, tabs and steps live in the URL without a dependency.
const CHANGE = 'routechange'

// Old bookmarks and shared links look like /#/invoices: rewrite them to /invoices.
if (window.location.hash.startsWith('#/')) window.history.replaceState(null, '', window.location.hash.slice(1))

const read = () => ({
  path: window.location.pathname.replace(/(.)\/+$/, '$1'),
  query: Object.fromEntries(new URLSearchParams(window.location.search)),
})

export function useRoute() {
  const [route, setRoute] = useState(read)
  useEffect(() => {
    const on = () => setRoute(read())
    window.addEventListener('popstate', on)
    window.addEventListener(CHANGE, on)
    on() // the URL may have changed before this effect subscribed
    return () => {
      window.removeEventListener('popstate', on)
      window.removeEventListener(CHANGE, on)
    }
  }, [])
  return route
}

export const go = (to, { replace = false } = {}) => {
  const { pathname, search } = window.location
  if (!replace && to === pathname + search) return
  window.history[replace ? 'replaceState' : 'pushState'](null, '', to)
  window.dispatchEvent(new Event(CHANGE))
}

// Keep clicks on in-app links from reloading the page.
document.addEventListener('click', (e) => {
  if (e.defaultPrevented || e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return
  const a = e.target.closest?.('a[href^="/"]')
  if (!a || a.target || a.hasAttribute('download') || a.getAttribute('href').startsWith('//')) return
  e.preventDefault()
  go(a.getAttribute('href'))
})

export const setQuery = (patch) => {
  const { path, query } = read()
  const next = { ...query, ...patch }
  for (const k of Object.keys(next)) if (next[k] === '' || next[k] == null) delete next[k]
  const qs = new URLSearchParams(next).toString()
  go(qs ? `${path}?${qs}` : path, { replace: true })
}

export function A({ to, children, ...rest }) {
  return createElement('a', { href: to, ...rest }, children)
}
