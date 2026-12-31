import { useEffect, useLayoutEffect, useRef, useState } from 'react'
import { useStore } from '../store'
import { todayISO } from '../lib/gst'
import { A, go } from '../lib/router'
import { Button, Icon } from '../components/ui'
import { APP_DOWNLOAD_URL } from '../lib/site'
import { statsApi } from '../lib/api'
import './landing.css'
import './landing-footer.css'

const FEATURES = [
  { icon: 'search', title: 'GSTIN lookup', text: 'Type a GSTIN and the state and tax split are worked out for you.' },
  { icon: 'file', title: 'GST and simple bills', text: 'Make a tax invoice with CGST, SGST or IGST, or a simple bill for customers without a GSTIN.' },
  { icon: 'share', title: 'Share and print', text: 'Send the bill on WhatsApp, download the PDF, or print on A4 or thermal paper.' },
  { icon: 'users', title: 'Udhaar ledger', text: 'See who still has to pay and record full or part payments.' },
  { icon: 'box', title: 'Customers and products', text: 'Save them once and pick them while you make a bill.' },
  { icon: 'download', title: 'Export and backup', text: 'Download monthly GST data for your CA, and keep a backup file of your records.' },
]

const STEPS = [
  { title: 'Create your account', text: 'Sign up with a login and password.' },
  { title: 'Set up your shop', text: 'Add your GSTIN or choose no GST, then your address, payment details and invoice numbers.' },
  { title: 'Add customers and products', text: 'Enter them ahead of time, or add a customer while billing.' },
  { title: 'Make the bill', text: 'Pick items and quantities. The totals and tax are calculated as you go.' },
  { title: 'Share it and track payment', text: 'Send or print the bill, then mark it paid when the money arrives.' },
]

function Download({ variant = 'card' }) {
  const [busy, setBusy] = useState(false)

  // The browser does not tell the page when a download from another site begins,
  // so the spinner is shown for a fixed time.
  useEffect(() => {
    if (!busy) return
    const timer = setTimeout(() => setBusy(false), 8000)
    return () => clearTimeout(timer)
  }, [busy])

  if (!APP_DOWNLOAD_URL) return <Button variant={variant} icon="download" disabled>Android app coming soon</Button>

  // No target="_blank": the file downloads and the visitor stays on this page.
  const start = (e) => {
    if (busy) e.preventDefault()
    else setBusy(true)
  }

  return (
    <a className={`btn btn--${variant} land__dl`} href={APP_DOWNLOAD_URL} onClick={start} aria-busy={busy}>
      {busy ? <span className="land__spin" aria-hidden="true" /> : <Icon name="download" size={18} />}
      <span role="status">{busy ? 'Starting download…' : 'Download Android app'}</span>
    </a>
  )
}

const STATS_KEY = 'azz.stats'
const STATS = [
  { key: 'invoices', label: 'Invoices made' },
  { key: 'today', label: 'Made today' },
  { key: 'users', label: 'Users' },
]

// The browser's last answer is shown at once, then replaced by the server's.
function useStats() {
  const [stats, setStats] = useState(() => {
    try {
      const saved = JSON.parse(localStorage.getItem(STATS_KEY))
      // "today" from an earlier day would be wrong.
      return saved && saved.day !== todayISO() ? { ...saved, today: null } : saved
    } catch { return null }
  })
  const [failed, setFailed] = useState(false)

  useEffect(() => {
    let alive = true
    const load = () => statsApi().then((s) => {
      if (!alive) return
      setStats(s)
      try { localStorage.setItem(STATS_KEY, JSON.stringify(s)) } catch { /* only a convenience */ }
    }).catch(() => { if (alive) setFailed(true) })
    load()
    const timer = setInterval(() => { if (document.visibilityState === 'visible') load() }, 60000)
    return () => { alive = false; clearInterval(timer) }
  }, [])

  return { stats, hidden: failed && !stats }
}

function Stats() {
  const { stats, hidden } = useStats()
  if (hidden) return null // never show made-up or empty numbers
  return (
    <dl className="land__stats">
      {STATS.map(({ key, label }) => (
        <div key={key}>
          <dt>{label}</dt>
          <dd className="fig">{typeof stats?.[key] === 'number' ? stats[key].toLocaleString('en-IN') : '\u2014'}</dd>
        </div>
      ))}
    </dl>
  )
}

// Fades blocks in as they scroll into view and out again once they leave,
// and tucks the top bar away while scrolling down.
function useScrollEffects(rootRef) {
  useLayoutEffect(() => {
    const root = rootRef.current
    const reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches
    if (!root || reduce || !('IntersectionObserver' in window)) return

    const items = root.querySelectorAll(REVEAL)
    // Two observers with different edges, so a block near the edge does not flicker.
    const show = new IntersectionObserver((entries) => {
      entries.forEach((e) => { if (e.isIntersecting) e.target.dataset.reveal = 'in' })
    }, { rootMargin: '0px 0px -8% 0px' })
    const hide = new IntersectionObserver((entries) => {
      entries.forEach((e) => { if (!e.isIntersecting) e.target.dataset.reveal = 'out' })
    })
    items.forEach((el) => {
      const index = Array.prototype.indexOf.call(el.parentElement.children, el)
      el.style.setProperty('--delay', `${(index % 3) * 80}ms`)
      el.dataset.reveal = 'out'
      show.observe(el)
      hide.observe(el)
    })

    const bar = root.querySelector('.land__top')
    let last = window.scrollY
    const onScroll = () => {
      const y = Math.max(window.scrollY, 0)
      if (Math.abs(y - last) < 8) return
      bar.dataset.hidden = String(y > last && y > 120)
      last = y
    }
    window.addEventListener('scroll', onScroll, { passive: true })

    return () => {
      show.disconnect()
      hide.disconnect()
      window.removeEventListener('scroll', onScroll)
      items.forEach((el) => { delete el.dataset.reveal })
      delete bar.dataset.hidden
    }
  }, [rootRef])
}

const REVEAL = [
  '.land__pitch > *',
  '.land__bill',
  '.land__sec:not(.land__app) h2',
  '.land__features li',
  '.land__steps li',
  '.land__app',
  '.land__intro > p',
  '.land__part',
].join(', ')
const openPage = (e) => {
  if (e.ctrlKey || e.metaKey || e.shiftKey) return // let "open in new tab" work
  e.preventDefault()
  e.stopPropagation()
  window.location.assign(e.currentTarget.getAttribute('href'))
}
export function Landing({ section }) {
  const rootRef = useRef(null)
  useScrollEffects(rootRef)
  const { state, dispatch } = useStore()
  const signedIn = state.signedIn
  const enter = (to) => { if (!signedIn) dispatch({ type: 'onboarded' }); go(to) }

  useEffect(() => {
    if (section === 'about') document.getElementById('about')?.scrollIntoView()
    else window.scrollTo(0, 0)
  }, [section])

  return (
    <div className="land" ref={rootRef}>
      <header className="land__top">
        <div className="wrap land__bar">
          <A to="/" className="wordmark land__logo">AzzInvoice</A>
          <nav className="land__nav" aria-label="Main">
            <A to="/about">About me</A>
            {signedIn
              ? <Button variant="ink" onClick={() => go('/')}>Open my shop</Button>
              : <Button variant="card" onClick={() => enter('/login')}>Log in</Button>}
          </nav>
        </div>
      </header>

      <main className="wrap">
        <section className="land__hero">
          <div className="land__pitch">
            <h1>Billing for your shop, without the paperwork</h1>
            <p className="lead">AzzInvoice is GST billing software for shops, retailers and distributors. Make GST and simple bills, keep track of udhaar, and use it on this website or in the Android app.</p>
            <div className="land__cta">
              {!signedIn && <Button variant="ink" icon="plus" onClick={() => enter('/signup')}>Create free account</Button>}
              <Download />
            </div>
          </div>
          <div className="stock land__bill">
            <div className="land__example" aria-label="Example bill" role="img">
              <p className="land__billhead"><strong>Tax invoice</strong><span className="fig">No. 0042</span></p>
              <p><span>Ceiling fan × 2</span><span className="fig">3,200.00</span></p>
              <p><span>Wall primer 10 L</span><span className="fig">1,100.00</span></p>
              <p className="land__sub"><span>CGST 9%</span><span className="fig">387.00</span></p>
              <p className="land__sub"><span>SGST 9%</span><span className="fig">387.00</span></p>
              <p className="land__total"><span>Total</span><span className="fig">&#8377;5,074.00</span></p>
            </div>
            <Stats />
          </div>
        </section>

        <section className="land__sec" aria-labelledby="does">
          <h2 id="does">What it does</h2>
          <ul className="land__features">
            {FEATURES.map((f) => (
              <li key={f.title}><Icon name={f.icon} size={22} /><h3>{f.title}</h3><p>{f.text}</p></li>
            ))}
          </ul>
        </section>

        <section className="land__sec" aria-labelledby="how">
          <h2 id="how">How it works</h2>
          <ol className="land__steps">
            {STEPS.map((s) => (<li key={s.title}><h3>{s.title}</h3><p>{s.text}</p></li>))}
          </ol>
        </section>

        <section className="land__sec stock land__app" aria-labelledby="app">
          <div>
            <h2 id="app">Get the app</h2>
            <p>Make bills at the counter or the godown, straight from your phone.</p>
          </div>
          <Download variant="ink" />
        </section>

        <section className="land__sec land__about" id="about" aria-labelledby="about-h">
          <div className="land__intro">
            <h2 id="about-h">About Me</h2>
            <p className="land__name">Hey! I’m Sheikh Azmatulla</p>
            <p>A Computer Science Engineering student specializing in Artificial Intelligence and Machine Learning, currently pursuing my 7th semester in Chhattisgarh, India.</p>
            <p>I’m from Korba, Chhattisgarh. I’m passionate about programming, exploring new technologies, and solving real-world problems through code. I enjoy turning ideas into practical applications and continuously experimenting with different ways to build better software.</p>
            <p>Beyond coding, I’m a gaming enthusiast. I enjoy playing Clash of Clans, FIFA Mobile, and open-world games. I love the strategy, creativity, exploration, and challenges that make these games interesting.</p>
          </div>

          <article className="land__part">
            <h3><span className="fig">01</span>What I Do</h3>
            <div>
              <p>I enjoy working on full-stack development, particularly with Python, Django, React, and modern web technologies. I like understanding how things work behind the scenes, designing user interfaces, building backend systems, and connecting everything into a functional application.</p>
              <p>I also actively explore AI-assisted development tools to improve my workflow, experiment with creative designs, and reduce development time.</p>
            </div>
          </article>

          <article className="land__part">
            <h3><span className="fig">02</span>Featured Project</h3>
            <div>
              <h4>AzzInvoice</h4>
              <p>A GST and simple billing app for small shops, retailers and distributors, available as a website and an Android app.</p>
              <p>It brings everyday billing into one place: making the bill, working out the tax, sharing it with the customer and keeping track of who still has to pay.</p>
              <p>Shop owners can create an account, set up their business, save customers and products, and make GST tax invoices or bills without tax.</p>
              <h5>What makes AzzInvoice interesting?</h5>
              <ul>
                <li>GSTIN lookup that fills in business details.</li>
                <li>Automatic CGST and SGST, or IGST for another state.</li>
                <li>Udhaar tracking for paid, partial and pending bills.</li>
                <li>A4 and thermal layouts, with PDF download, sharing and printing.</li>
                <li>Monthly GSTR-1 CSV export.</li>
                <li>PIN or fingerprint lock in the Android app.</li>
              </ul>
              <h5>Technology Stack</h5>
              <dl className="land__stack">
                <div><dt>Web</dt><dd>React, Vite, JavaScript</dd></div>
                <div><dt>Android app</dt><dd>Flutter, Dart, Riverpod</dd></div>
                <div><dt>Backend</dt><dd>Python, Django, Django REST Framework</dd></div>
                <div><dt>Data Storage</dt><dd>On your device, synced to your account (SQLite on the server)</dd></div>
                <div><dt>Authentication</dt><dd>Django REST Framework token authentication</dd></div>
              </dl>
              <p>The Django backend handles login, business profiles, GSTIN lookup and sync. Invoices, customers and products are saved on the user’s device first and synced to their account when online.</p>
              <p>I used AI-assisted coding to speed up parts of the development while staying involved in the technical decisions, integration and problem-solving.</p>
            </div>
          </article>

          <article className="land__part">
            <h3><span className="fig">03</span>My Philosophy</h3>
            <div>
              <p>I believe coding is more than learning programming languages. It’s about identifying problems, thinking of solutions, and having the ability to turn those solutions into reality.</p>
              <p>I’m always interested in learning something new, experimenting with ideas, and building projects that solve actual problems.</p>
              <p className="land__motto">Keep exploring.<br />Keep experimenting.<br />Keep building.</p>
            </div>
          </article>
        </section>
      </main>

      {/* Plain links: these are static pages, outside the app's router. */}
      <footer className="wrap land__foot">
        <nav aria-label="More about AzzInvoice">
          <a href="/features/" onClick={openPage}>Features</a>
          <a href="/gst-billing-software/" onClick={openPage}>GST billing software</a>
          <a href="/industries/" onClick={openPage}>Who it is for</a>
          <a href="/blog/" onClick={openPage}>Guides</a>
          <a href="/faq/" onClick={openPage}>FAQ</a>
        </nav>
      </footer>
    </div>
  )
}