const KEY = 'rangbill.theme'
export const getThemePref = () => { try { return localStorage.getItem(KEY) || 'system' } catch { return 'system' } }

export function applyTheme(pref = getThemePref()) {
  const dark = pref === 'dark' || (pref === 'system' && window.matchMedia('(prefers-color-scheme: dark)').matches)
  document.documentElement.dataset.theme = dark ? 'dark' : 'light'
  document.querySelector('meta[name="theme-color"]')?.setAttribute('content', dark ? '#1d1a18' : '#f6f3f0')
}

export function setThemePref(pref) {
  try { localStorage.setItem(KEY, pref) } catch { /* private mode: applies for this visit only */ }
  applyTheme(pref)
}

export function watchSystemTheme() {
  window.matchMedia('(prefers-color-scheme: dark)').addEventListener('change', () => { if (getThemePref() === 'system') applyTheme('system') })
}