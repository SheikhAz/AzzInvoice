// Writes the public pages, sitemap.xml, robots.txt, llms.txt and 404.html into public/. No dependencies.
// Optional: GA_ID=G-XXXX GSC_TOKEN=xxxx node scripts/build-seo.mjs
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { pages, faqs } from './seo-content.mjs'
import { BILLS } from './seo-bills.mjs'

const SITE = 'https://azz-invoice.vercel.app'
const OUT = join(dirname(fileURLToPath(import.meta.url)), '..', 'public')
const { GA_ID = '', GSC_TOKEN = '' } = process.env

const esc = (s) => s.replace(/&/g, '&amp;').replace(/"/g, '&quot;').replace(/</g, '&lt;')
const strip = (s) => s.replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim()
const ld = (o) => `<script type="application/ld+json">${JSON.stringify(o).replace(/</g, '\\u003c')}</script>`
const person = { '@type': 'Person', '@id': `${SITE}/about/#developer`, name: 'Sheikh Azmatulla', url: `${SITE}/about/` }
const byPath = Object.fromEntries(pages.map((p) => [p.path, p]))
const trail = (p) => [{ path: '/', crumb: 'Home' }, ...(p.parent ? [byPath[p.parent]] : []), p]

function schema(p) {
  const url = SITE + p.path
  const graph = [
    { '@type': p.about ? 'AboutPage' : p.faq ? 'FAQPage' : 'WebPage', '@id': url, url, name: p.title, description: p.description, inLanguage: 'en-IN', isPartOf: { '@id': `${SITE}/#website` },
      ...(p.faq ? { mainEntity: faqs.map(([q, a]) => ({ '@type': 'Question', name: q, acceptedAnswer: { '@type': 'Answer', text: strip(a) } })) } : {}) },
    { '@type': 'BreadcrumbList', itemListElement: trail(p).map((c, i) => ({ '@type': 'ListItem', position: i + 1, name: c.crumb, item: SITE + c.path })) },
  ]
  if (p.article) graph.push({ '@type': 'Article', headline: p.h1, description: p.description, datePublished: p.updated, dateModified: p.updated, author: person, publisher: person, image: `${SITE}/og-image.png`, mainEntityOfPage: { '@id': url } })
  if (p.about) graph.push(person)
  return ld({ '@context': 'https://schema.org', '@graph': graph })
}

// Analytics runs on these public pages only, never inside the app, where URLs can hold customer names.
const analytics = GA_ID ? `<script async src="https://www.googletagmanager.com/gtag/js?id=${GA_ID}"></script>
<script>window.dataLayer=window.dataLayer||[];function gtag(){dataLayer.push(arguments)}gtag('js',new Date());gtag('config','${GA_ID}',{page_location:location.origin+location.pathname});addEventListener('click',function(e){var a=e.target.closest('[data-event]');if(a)gtag('event',a.dataset.event)})</script>` : ''

const head = ({ title, description, path, type = 'website', noindex = false, extra = '' }) => `<!doctype html>
<html lang="en-IN">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(title)}</title>
<meta name="description" content="${esc(description)}">
${noindex ? '<meta name="robots" content="noindex">' : `<link rel="canonical" href="${SITE}${path}">
<meta property="og:type" content="${type}">
<meta property="og:site_name" content="AzzInvoice">
<meta property="og:locale" content="en_IN">
<meta property="og:title" content="${esc(title)}">
<meta property="og:description" content="${esc(description)}">
<meta property="og:url" content="${SITE}${path}">
<meta property="og:image" content="${SITE}/og-image.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="AzzInvoice: GST and simple bills for shops in India">
<meta name="twitter:card" content="summary_large_image">`}
${GSC_TOKEN ? `<meta name="google-site-verification" content="${esc(GSC_TOKEN)}">` : ''}
<meta name="theme-color" content="#f6f3f0">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preconnect" href="https://api.fontshare.com" crossorigin>
<link rel="stylesheet" href="https://api.fontshare.com/v2/css?f[]=general-sans@400,500,600&display=swap">
<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Geist+Mono:wght@400&display=swap">
<link rel="stylesheet" href="/pages.css">
${extra}
</head>`

const chrome = (main) => `<body>
<a class="skip" href="#main">Skip to content</a>
<header class="top"><a class="brand" href="/">AzzInvoice</a><nav aria-label="Main"><a href="/features/">Features</a><a href="/industries/">Who it is for</a><a href="/blog/">Guides</a><a href="/faq/">FAQ</a></nav></header>
<main id="main">
${main}
</main>
<footer><nav aria-label="Footer"><a href="/">Home</a><a href="/gst-billing-software/">GST billing software</a><a href="/features/">Features</a><a href="/about/">About</a><a href="/faq/">FAQ</a></nav></footer>
</body>
</html>
`

// Simple line icons, drawn inline so the page needs no scripts or extra requests.
const ICONS = {
  file: 'M6 3h9l4 4v14H6zM14 3v5h5M9 13h7M9 17h7', search: 'M11 4a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM16 16l5 5',
  users: 'M9 11a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM2 21c0-4 3-6 7-6s7 2 7 6M17 4a4 4 0 0 1 0 7M19 15c2 1 3 3 3 6',
  share: 'M12 15V3M8 7l4-4 4 4M5 12v9h14v-9', box: 'M3 7l9-4 9 4v10l-9 4-9-4zM3 7l9 4 9-4M12 11v10',
  download: 'M12 3v12M7 10l5 5 5-5M4 21h16', shop: 'M4 10v11h16V10M3 10l2-7h14l2 7zM10 21v-6h4v6',
  lock: 'M6 11h12v10H6zM8 11V7a4 4 0 0 1 8 0v4',
}
const icon = (n) => `<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="${ICONS[n]}"/></svg>`
const crumbNav = (p) => { const c = trail(p); return `<nav class="crumbs" aria-label="Breadcrumb"><ol>${c.map((x, i) => `<li>${i === c.length - 1 ? `<span aria-current="page">${x.crumb}</span>` : `<a href="${x.path}">${x.crumb}</a>`}</li>`).join('')}</ol></nav>` }
const linkCards = (items) => `<ul class="cards">${items.map((x) => `<li><h2><a href="${x.path}">${x.crumb}</a></h2><p>${x.description}</p></li>`).join('')}</ul>`

// Each <h2> section of the page text becomes its own card.
function sections(p) {
  if (p.cards) return `<section aria-labelledby="does"><h2 id="does">What it does</h2><ul class="cards">${p.cards.map(([i, t, d]) => `<li>${icon(i)}<h3>${t}</h3><p>${d}</p></li>`).join('')}</ul></section><section class="note">${p.body}</section>`
  if (p.list) return linkCards(pages.filter((x) => x.article))
  if (p.path === '/industries/') return linkCards(pages.filter((x) => x.parent === p.path)) + `<section class="note">${p.body.replace(/^<ul>.*?<\/ul>/s, '')}</section>`
  const blocks = p.body.split(/(?=<h2>)/).filter((x) => x.trim())
  return `<div class="panels${p.article ? ' panels--read' : ''}">${blocks.map((x) => `<section class="panel">${x}</section>`).join('')}</div>`
}

function render(p) {
  const main = `${crumbNav(p)}
<section class="hero"><div><h1>${p.h1}</h1><p class="lead">${p.lead}</p>${p.article ? `<p class="by">By <a href="/about/">Sheikh Azmatulla</a> · Updated <time datetime="${p.updated}">31 December 2026</time></p>` : ''}<p class="actions"><a class="button" href="/signup" data-event="sign_up_click">Create free account</a><a class="button button--card" href="${p.path === '/features/' ? '/gst-billing-software/">How GST billing works' : '/features/">See all features'}</a></p></div>${BILLS[p.path]}</section>
${sections(p)}
<section class="band"><h2>Make your first bill</h2><a class="button" href="/signup" data-event="sign_up_click">Create free account</a></section>`
  return head({ ...p, type: p.article ? 'article' : 'website', extra: `${schema(p)}\n${analytics}` }) + chrome(main).replace('<body>', '<body class="wide">')
}

const write = (file, text) => { mkdirSync(dirname(join(OUT, file)), { recursive: true }); writeFileSync(join(OUT, file), text) }

for (const p of pages) write(`${p.path.slice(1)}index.html`, render(p))

write('404.html', head({ title: 'Page not found | AzzInvoice', description: 'This page does not exist.', path: '/404', noindex: true }) +
  chrome('<h1>Page not found</h1><p>The address may be mistyped, or the page has moved.</p><p><a class="button" href="/">Go to the home page</a></p>'))

const urls = ['/', ...pages.map((p) => p.path)]
write('sitemap.xml', `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.map((u) => `  <url><loc>${SITE}${u}</loc></url>`).join('\n')}
</urlset>
`)

// App screens are not listed as Disallow: a crawler must be able to fetch them to see their noindex.
write('robots.txt', `# Search and AI crawlers (Googlebot, Bingbot, OAI-SearchBot, PerplexityBot, GPTBot) are all allowed.
# GPTBot is for model training. To opt out, add:
#   User-agent: GPTBot
#   Disallow: /
User-agent: *
Allow: /

Sitemap: ${SITE}/sitemap.xml
`)

write('llms.txt', `# AzzInvoice

> Billing software for shops, retailers and distributors in India. GST tax invoices and bills without tax, udhaar (credit) tracking, PDF and printing, monthly GST CSV export. Website and Android app.

Not included: stock tracking, barcode scanning, e-invoicing (IRN), e-way bills, accounting, return filing.

## Pages
${pages.filter((p) => !p.list).map((p) => `- [${p.h1}](${SITE}${p.path}): ${p.description}`).join('\n')}
`)

write('pages.css', `:root{color-scheme:light dark;--bg:#f6f3f0;--card:#fffdfa;--ink:#2a2421;--muted:#6b625d;--rule:#ded6d0;--accent:#a93d27}
@media (prefers-color-scheme:dark){:root{--bg:#171311;--card:#231e1b;--ink:#f2eeea;--muted:#b0a7a1;--rule:#3b332f;--accent:#f08a70}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:1rem/1.65 "General Sans",system-ui,sans-serif}
a{color:var(--accent);text-underline-offset:3px}
a:focus-visible{outline:2px solid var(--accent);outline-offset:2px}
.skip{position:absolute;top:-5rem}.skip:focus{top:.5rem;left:.5rem;background:var(--card);padding:.5rem}
.top,main,footer{max-width:46rem;margin:0 auto;padding:1rem}
.top{display:flex;flex-wrap:wrap;justify-content:space-between;gap:.5rem}
.brand{font-weight:600;font-size:1.25rem;color:var(--ink);text-decoration:none}
nav{display:flex;flex-wrap:wrap;gap:.25rem 1rem}
nav a{display:inline-block;padding:.35rem 0}.crumbs a{padding:0}
h1{font-size:clamp(1.75rem,6vw,2.5rem);line-height:1.15;letter-spacing:-.02em;margin:.5rem 0}
h2{font-size:1.25rem;line-height:1.3;margin:2rem 0 .5rem}
.lead{font-size:1.15rem;color:var(--muted)}.by,.crumbs{font-size:.875rem;color:var(--muted)}
.crumbs ol{display:flex;flex-wrap:wrap;gap:.5rem;list-style:none;padding:0;margin:0}.crumbs li+li::before{content:"/";margin-right:.5rem}
table{border-collapse:collapse;width:100%;font-size:.9rem}th,td{border-bottom:1px solid var(--rule);padding:.5rem;text-align:left;vertical-align:top}
.cta{background:var(--card);border:1px solid var(--rule);border-radius:12px;padding:1rem 1.25rem;margin-top:2.5rem}
.button{display:inline-block;background:var(--ink);color:var(--bg);padding:.7rem 1.1rem;border-radius:8px;text-decoration:none;font-weight:500}
footer{border-top:1px solid var(--rule);margin-top:2rem}
.wide .top,.wide main,.wide footer{max-width:70rem;padding-inline:1.5rem}
.hero{grid-template-columns:minmax(0,1fr);display:grid;gap:2.5rem;align-items:center;padding:2rem 0 3rem}
@media (min-width:56rem){.hero{grid-template-columns:1.2fr 1fr;padding:4rem 0}}
.hero h1{font-size:clamp(2.25rem,6vw,3.75rem);font-weight:600}
.hero h1::before{content:"";display:block;width:3.3rem;height:5px;background:var(--accent);margin-bottom:1.25rem}
.actions{display:flex;flex-wrap:wrap;gap:.75rem}
.button--card{background:var(--card);color:var(--ink);border:1px solid var(--rule)}
.bill{--ink:#2a2421;background:#fffdfa;color:var(--ink);padding:1.75rem 1.5rem 2rem;border-radius:18px 18px 0 0;font-family:"Geist Mono",ui-monospace,monospace;font-size:.9rem;
 -webkit-mask:conic-gradient(from -45deg at bottom,#0000,#000 1deg 89deg,#0000 90deg) 50%/22px 100%;mask:conic-gradient(from -45deg at bottom,#0000,#000 1deg 89deg,#0000 90deg) 50%/22px 100%}
.bill p{display:flex;justify-content:space-between;gap:1rem;margin:.6rem 0}
.bill .billhead{border-bottom:1px dashed #ded6d0;padding-bottom:.75rem;font-family:"General Sans",system-ui,sans-serif}
.bill .sub{color:#6b625d}.bill .total{border-top:1px solid #2a2421;padding-top:.75rem;font-size:1.15rem}
.wide h2{font-size:1.75rem}
.cards{list-style:none;padding:0;display:grid;gap:1rem;grid-template-columns:repeat(auto-fit,minmax(15rem,1fr))}
.cards li{background:var(--card);border:1px solid var(--rule);border-radius:16px;padding:1.5rem;box-shadow:0 12px 24px -18px #0006}
.cards svg{color:var(--accent)}.cards h3{margin:.75rem 0 .25rem;font-size:1.1rem}.cards p{margin:0;color:var(--muted);font-size:.95rem}
.note{max-width:46rem}
.band{display:flex;flex-wrap:wrap;justify-content:space-between;align-items:center;gap:1rem;background:var(--card);border:1px solid var(--rule);border-radius:18px;padding:1.5rem 2rem;margin-top:3rem}
.band h2{margin:0}
.wide .crumbs{padding-top:.5rem}
.panels{display:grid;gap:1rem;grid-template-columns:repeat(auto-fit,minmax(min(100%,20rem),1fr));align-items:start}
.panels--read{grid-template-columns:minmax(0,1fr);max-width:48rem}
.panel{background:var(--card);border:1px solid var(--rule);border-radius:16px;padding:1.5rem;min-width:0;overflow-x:auto;box-shadow:0 12px 24px -18px #0006}
.panel h2{font-size:1.25rem;margin:0 0 .5rem}.panel :last-child{margin-bottom:0}
.cards h2{font-size:1.15rem;margin:0 0 .5rem}
.t-green{--band:#00663a;--tint:#ffe87a}.t-graphite{--band:#222;--tint:#d6d6d6}.t-navy{--band:#142850;--tint:#e8c468}
.t-maroon{--band:#6e1828;--tint:#f8e2c8}.t-blue{--band:#174e8c;--tint:#bee0fa}.t-teal{--band:#0e6064;--tint:#b2ecde}
.bill{position:relative;min-width:0}.billbody p{margin:.6rem 0}
.bill .billhead{display:flex;justify-content:space-between;gap:1rem;border-bottom:1px dashed #ded6d0;padding-bottom:.75rem;font-family:"General Sans",system-ui,sans-serif}
.bill .meta{display:block;color:#6b625d;font-size:.8rem}
.bill .due{font-weight:700;color:#a93d27}
.bill .mark{display:block;background:#ffe9b8;border-radius:6px;padding:.4rem .6rem;font-size:.8rem}
.bill--a4{-webkit-mask:none;mask:none;border-radius:8px;padding:0 0 1rem;overflow:hidden;box-shadow:0 24px 40px -24px #0009}
.bill--a4 .billhead{background:var(--band);color:var(--tint);border-bottom:5px solid var(--tint);padding:1.25rem 1.5rem}
.bill--a4 .meta,.bill--a4 .billbody{margin-inline:1.5rem}.bill--a4 .total{background:var(--band);color:var(--tint);border:0;padding:.6rem .75rem;border-radius:6px}
.bill--thermal{width:100%;max-width:18rem;justify-self:center;border-radius:0;padding:1.25rem 1.1rem 1.75rem;font-size:.8rem}
.bill--thermal .billhead{flex-direction:column;align-items:center;gap:0;font-family:inherit}.bill--thermal .meta{text-align:center}
.stamp{position:absolute;right:1.25rem;top:3.5rem;border:3px solid #a93d27;color:#a93d27;border-radius:8px;padding:.1rem .8rem;font:600 1.3rem "General Sans",system-ui,sans-serif;text-transform:uppercase;transform:rotate(-10deg)}
.pair{display:grid;gap:1rem;align-items:center}@media (min-width:36rem){.pair{grid-template-columns:1fr 1fr}}
.pair .bill{font-size:.75rem}.pair .bill--a4 .meta,.pair .bill--a4 .billbody{margin-inline:.75rem}.pair .billhead{padding-inline:.75rem}
@media (prefers-reduced-motion:no-preference){@supports (animation-timeline:view()){.cards li{animation:rise linear both;animation-timeline:view();animation-range:entry 0% entry 60%}@keyframes rise{from{opacity:0;transform:translateY(24px)}}}}
`)

console.log(`Wrote ${pages.length} pages, sitemap (${urls.length} URLs), robots.txt, llms.txt, 404.html`)
