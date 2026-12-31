// Writes the public pages, sitemap.xml, robots.txt, llms.txt and 404.html into public/. No dependencies.
// Optional: GA_ID=G-XXXX GSC_TOKEN=xxxx node scripts/build-seo.mjs
import { mkdirSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { pages, faqs } from './seo-content.mjs'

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

function render(p) {
  const crumbs = trail(p)
  const list = p.list ? `<ul>${pages.filter((x) => x.article).map((x) => `<li><a href="${x.path}">${x.h1}</a><br>${x.description}</li>`).join('')}</ul>` : ''
  const main = `<nav class="crumbs" aria-label="Breadcrumb"><ol>${crumbs.map((c, i) => `<li>${i === crumbs.length - 1 ? `<span aria-current="page">${c.crumb}</span>` : `<a href="${c.path}">${c.crumb}</a>`}</li>`).join('')}</ol></nav>
<article>
<h1>${p.h1}</h1>
<p class="lead">${p.lead}</p>
${p.article ? `<p class="by">By <a href="/about/">Sheikh Azmatulla</a> · Updated <time datetime="${p.updated}">31 December 2026</time></p>` : ''}
${p.body}${list}
</article>
<aside class="cta"><p><strong>Try AzzInvoice.</strong> Creating an account is free.</p><a class="button" href="/signup" data-event="sign_up_click">Create free account</a></aside>`
  return head({ ...p, type: p.article ? 'article' : 'website', extra: `${schema(p)}\n${analytics}` }) + chrome(main)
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
`)

console.log(`Wrote ${pages.length} pages, sitemap (${urls.length} URLs), robots.txt, llms.txt, 404.html`)
