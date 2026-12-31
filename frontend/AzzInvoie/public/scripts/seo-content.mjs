// Content for the public, crawlable pages. Edit here, then run: node scripts/build-seo.mjs
// Only describe what the app really does. When a feature changes, change this file too.

const UPDATED = '2026-12-31'

const RULE46 = 'https://taxinformation.cbic.gov.in/content/html/tax_repository/gst/rules/cgst_rules/active/chapter6/rule46_v1.00.html'
const INVOICE_RULES = 'https://cbic-gst.gov.in/gst-invoice-rules.html'
const RATE_FAQ = 'https://gstcouncil.gov.in/sites/default/files/2025-09/faq.pdf'
const ext = (href, text) => `<a href="${href}" rel="noopener">${text}</a>`

const LIMITS = `<p>AzzInvoice is a billing app, not a full accounting or stock system. It does not currently track stock levels, scan barcodes, generate e-invoices (IRN) or e-way bills, keep purchase and expense books, or file returns for you.</p>`
const UNITS = 'Litre, ML, Kg, Piece, Tin, Bucket and Carton'

export const faqs = [
  ['What is AzzInvoice?', `<p>AzzInvoice is billing software for shops, retailers and distributors in India. It makes GST tax invoices and bills without tax, records who has paid, and is available as a website and an Android app.</p>`],
  ['What is billing software?', `<p>Billing software creates bills and keeps a record of them. You choose a customer and items, it calculates the amounts and tax, and you print or share the result. It saves the arithmetic and makes old bills easy to find.</p>`],
  ['What is GST billing software?', `<p>GST billing software is billing software that also works out Goods and Services Tax: the rate on each line, the CGST and SGST or IGST split, HSN codes and the tax totals that go on a tax invoice.</p>`],
  ['How does GST invoicing work in India?', `<p>A GST-registered seller issues a tax invoice for taxable supplies. A sale within one state is charged CGST plus SGST (or UTGST); a sale to another state is generally charged IGST. The invoice carries the particulars listed in ${ext(RULE46, 'Rule 46 of the CGST Rules')}, such as both parties' details, a serial number, the date, HSN codes, taxable value and tax amounts.</p>`],
  ['Can a small business use AzzInvoice?', `<p>Yes, if you mainly need to make bills and follow up payments. It works for GST-registered and unregistered shops. If you need stock tracking, barcode billing or e-invoicing, choose software that has those.</p>`],
  ['How can a retailer generate a GST invoice with AzzInvoice?', `<ol><li>Create an account.</li><li>Set up your shop with your GSTIN, state and address.</li><li>Start a new bill and add the customer. A GSTIN is optional for a customer who does not have one.</li><li>Add products with quantity, price, GST rate and HSN code.</li><li>Check the totals, save, then print or share the bill.</li></ol>`],
  ['What is the difference between billing and accounting software?', `<p>Billing software records your sales: bills, customers and payments received. Accounting software records all money in and out, including purchases and expenses, and produces ledgers and statements such as profit and loss. AzzInvoice is billing software.</p>`],
  ['How can distributors manage invoices?', `<p>Use one numbering series, save each retailer once with their GSTIN, record every payment against its bill, and review unpaid bills regularly. In AzzInvoice you can search bills by number, customer or GSTIN, filter by date and payment status, and record part payments.</p>`],
  ['How can I manage customers and products?', `<p>Save each customer and product once and pick them while billing. AzzInvoice keeps the customer's GSTIN, state and phone, and each product's price, unit, pack size, HSN code and GST rate. It does not count stock.</p>`],
  ['How do I choose billing software for my business?', `<p>List what you do every day, then test those tasks: make a real bill, print it on your printer, record a part payment, export a month of data, and try it with a weak connection. Also check how you get your data out. See our <a href="/blog/choose-billing-software-small-business-india/">guide to choosing billing software</a>.</p>`],
  ['Does AzzInvoice work without internet?', `<p>Bills are saved on your device first, so you can keep billing when the signal drops. When you are online, customers, products and invoices sync to your account. Creating an account, logging in and GSTIN lookup need a connection.</p>`],
  ['Where is my data stored?', `<p>Records are saved on your device. When you are signed in and online, business details, customers, products and invoices also sync to your account on the AzzInvoice server so they appear on your other devices. You can download a backup file at any time.</p>`],
  ['Can I use AzzInvoice on more than one device?', `<p>Yes, records sync to your account. A bill can be viewed on your other devices, but it can be edited, downloaded or printed only on the device that created it.</p>`],
  ['Which units can products use?', `<p>${UNITS}. There is currently no metre, box, dozen or pair unit.</p>`],
  ['Does AzzInvoice file GST returns?', `<p>No. It can download a month of GST bills as a CSV, with GSTIN, place of supply and tax split, for you or your CA to use when preparing GSTR-1.</p>`],
]

const industry = (slug, name, o) => ({
  path: `/industries/${slug}/`, crumb: name, parent: '/industries/', title: o.title, description: o.description, h1: o.h1,
  lead: o.lead, body: o.body + `<h2>What it does not do</h2>${o.gap || ''}${LIMITS}`,
})

const article = (slug, o) => ({ path: `/blog/${slug}/`, parent: '/blog/', article: true, updated: UPDATED, crumb: o.h1, ...o })

export const pages = [
  {
    path: '/features/', crumb: 'Features', title: 'Features: GST bills, udhaar and exports | AzzInvoice',
    description: 'What AzzInvoice does: GST and simple bills, GSTIN lookup, udhaar tracking, PDF, A4 and thermal printing, monthly GSTR-1 CSV and backups.',
    h1: 'AzzInvoice features', lead: 'AzzInvoice covers the daily billing job: make the bill, share it, and follow up the money.',
    body: `<h2>GST and simple bills</h2><p>Make a tax invoice with CGST and SGST, or IGST for another state. Shops without GST registration make bills with no tax. Rates of 0%, 5%, 18% and 40% can be chosen per line, with HSN codes and line discounts.</p>
<h2>GSTIN lookup</h2><p>Type a customer's GSTIN to check its format and get the state. When the lookup service has the business, its name and address are filled in; if it does not answer, enter them by hand.</p>
<h2>Udhaar and payments</h2><p>Mark bills paid, part paid or pending. Record payments by cash, UPI, bank or cheque and see what each customer still owes.</p>
<h2>Share and print</h2><p>Download a PDF, share it through WhatsApp, or print on A4 or thermal paper. Add your bank details, UPI ID and UPI QR image, and pick a PDF colour theme.</p>
<h2>Customers and products</h2><p>Save them once and reuse them. Products can use these units: ${UNITS}.</p>
<h2>Export, backup and more</h2><ul><li>Monthly GST CSV for preparing GSTR-1.</li><li>Backup file download and restore.</li><li>More than one business in one account.</li><li>Light and dark themes.</li><li>PIN or fingerprint lock in the Android app.</li></ul>
<h2>What it does not do</h2>${LIMITS}`,
  },
  {
    path: '/gst-billing-software/', crumb: 'GST billing software', title: 'GST Billing Software for Indian Shops | AzzInvoice',
    description: 'Make GST tax invoices with CGST, SGST or IGST, HSN codes and GSTIN lookup, then share, print and export them. Website and Android app.',
    h1: 'GST billing software for shops and distributors', lead: 'AzzInvoice works out the tax split from your state and your customer’s state, and puts it on a bill you can print or send.',
    body: `<h2>How the tax is calculated</h2><p>Each line is quantity × price, less any discount. The GST rate is applied to that taxable value. If your state and the customer’s state match, the tax is split into CGST and SGST. If they differ, it is IGST. The bill total is rounded to the nearest rupee and the round-off is shown.</p>
<h3>Example</h3><p>A taxable value of ₹1,000 at 18% within one state gives CGST ₹90, SGST ₹90 and a total of ₹1,180.</p>
<h2>Make your first GST invoice</h2><ol><li>Create an account and add your GSTIN, state and address.</li><li>Add a customer, with GSTIN if they have one.</li><li>Add items with rate, GST percentage and HSN code.</li><li>Save the bill, then share or print it.</li></ol>
<h2>Check your invoice meets the rules</h2><p>You are responsible for the contents of your tax invoices. Compare a sample with ${ext(RULE46, 'Rule 46')}, including the reverse-charge statement, and ask your CA if you are in the composition scheme, make exempt supplies, or need e-invoicing.</p>
<p>Related: <a href="/blog/gst-invoice-vs-regular-invoice/">GST invoice vs regular invoice</a> · <a href="/features/">all features</a></p>`,
  },
  {
    path: '/industries/', crumb: 'Who it is for', title: 'Billing software by business type | AzzInvoice',
    description: 'How retailers, distributors, hardware stores and paint shops can use AzzInvoice for billing, and where it may not fit.',
    h1: 'Who AzzInvoice is for', lead: 'Businesses that sell goods and need quick bills, GST invoices and a record of who still owes money.',
    body: `<ul><li><a href="/industries/retail/">Retail shops</a></li><li><a href="/industries/distributors/">Distributors and wholesalers</a></li><li><a href="/industries/hardware-stores/">Hardware stores</a></li><li><a href="/industries/paint-shops/">Paint shops</a></li></ul>
<p>Other shops can use it too. Before switching, check that the product units (${UNITS}) suit what you sell.</p>${LIMITS}`,
  },
  industry('retail', 'Retail shops', {
    title: 'Retail Billing Software for Small Shops | AzzInvoice', description: 'Counter billing for small retailers: quick bills, GST or non-GST, thermal or A4 print, and udhaar tracking.',
    h1: 'Billing for retail shops', lead: 'Make a bill at the counter, print it on a thermal or A4 printer, and note whether it was paid.',
    body: `<h2>A sale at the counter</h2><p>Use Quick bill: pick a saved customer or type a name, add items, choose paid, part paid or on credit, and generate the bill. New customers and products are saved as you go.</p>
<h2>Regular customers on udhaar</h2><p>Each bill keeps its payments. When a customer pays something towards what they owe, record the amount and see what remains.</p>
<h2>With or without GST</h2><p>If your shop is not registered, choose “No GST” during setup and your bills carry no tax.</p>`,
  }),
  industry('distributors', 'Distributors and wholesalers', {
    title: 'Billing Software for Distributors, Wholesalers | AzzInvoice', description: 'B2B billing with GSTIN lookup, IGST for other states, vehicle number, part payments and invoice search.',
    h1: 'Billing for distributors and wholesalers', lead: 'Bill retailers with their GSTIN, note the delivery vehicle, and follow up payments that arrive in parts.',
    body: `<h2>Billing another business</h2><p>Enter the buyer’s GSTIN to set the state and tax split. Add the vehicle number to the bill when goods go out on one. Sales to another state show IGST.</p>
<h2>Following up receivables</h2><p>Filter invoices by date and payment status, search by number, customer or GSTIN, and record part payments by cash, UPI, bank or cheque.</p>
<h2>Month end</h2><p>Download the month’s GST bills as a CSV and send it to your CA.</p>`,
    gap: '<p>There are no customer-wise price lists, sales-person logins or dispatch tracking.</p>',
  }),
  industry('hardware-stores', 'Hardware stores', {
    title: 'Billing Software for Hardware Stores | AzzInvoice', description: 'Bill hardware sales by piece, kg, carton or tin with HSN codes, line discounts and credit tracking.',
    h1: 'Billing for hardware stores', lead: 'Save the items you sell often with their unit, price and HSN code, and keep track of contractor credit.',
    body: `<h2>Items and units</h2><p>Sell fittings by the piece, nails by the kilogram, or bulk goods by the carton. Quantities can have decimals, and each line can carry its own GST rate and discount.</p>
<h2>Contractor accounts</h2><p>Save each contractor once. Bills left pending or part paid stay visible until you record the money.</p>`,
    gap: '<p>There is no metre, foot or box unit, so goods sold by length need a workaround such as billing per piece.</p>',
  }),
  industry('paint-shops', 'Paint shops', {
    title: 'Billing Software for Paint Shops | AzzInvoice', description: 'Paint shop billing with litre and bucket packs, brand and shade on products, paint HSN codes and udhaar tracking.',
    h1: 'Billing for paint shops', lead: 'Store brand, shade and pack size with each product, so the right tin is on the bill.',
    body: `<h2>Products the way paint is sold</h2><p>Use Litre, ML, Kg, Tin or Bucket with common pack sizes. Search saved products by name, brand, HSN or shade. Common paint HSN codes are one tap away.</p>
<h2>Painters and contractors</h2><p>Record part payments against their bills and see the balance still due.</p>`,
    gap: '<p>There is no tinting-formula or shade-card management.</p>',
  }),
  {
    path: '/faq/', crumb: 'FAQ', faq: true, title: 'Billing and GST invoice questions | AzzInvoice',
    description: 'Plain answers about billing software, GST invoices, offline use, data storage, units and what AzzInvoice does not do.',
    h1: 'Frequently asked questions', lead: 'Short answers about billing, GST invoicing and AzzInvoice.',
    body: faqs.map(([q, a]) => `<h2>${q}</h2>${a}`).join('\n'),
  },
  {
    path: '/about/', crumb: 'About', about: true, title: 'About AzzInvoice and its developer',
    description: 'AzzInvoice is a billing app built by Sheikh Azmatulla, a computer science engineering student in Chhattisgarh, India.',
    h1: 'About AzzInvoice', lead: 'A GST and simple billing app for small shops, retailers and distributors, available as a website and an Android app.',
    body: `<h2>The developer</h2><p>AzzInvoice is built by Sheikh Azmatulla, a Computer Science Engineering student specialising in Artificial Intelligence and Machine Learning, from Chhattisgarh, India.</p>
<h2>How it is built</h2><p>The website uses React and Vite, the Android app uses Flutter, and the backend uses Python and Django REST Framework. AI-assisted coding was used to speed up parts of the development.</p>
<h2>Your data</h2><p>Records are saved on your device and, when you are signed in and online, synced to your account on the server.</p>`,
  },
  {
    path: '/blog/', crumb: 'Guides', title: 'Billing and GST guides for shop owners | AzzInvoice',
    description: 'Practical guides on GST billing software, invoice types, choosing billing software and avoiding billing mistakes.',
    h1: 'Guides', lead: 'Practical reading on billing for Indian shops.', body: '', list: true,
  },
  article('what-is-gst-billing-software', {
    title: 'What Is GST Billing Software? A Plain Guide', description: 'What GST billing software does, what it does not do, and whether your shop needs it.',
    h1: 'What is GST billing software?', lead: 'It is software that makes your bills and works out the GST on them, so you do not calculate it by hand.',
    body: `<h2>What it does</h2><ul><li>Keeps your business details, GSTIN and invoice numbering.</li><li>Applies a GST rate to each item.</li><li>Splits tax into CGST and SGST, or charges IGST, based on place of supply.</li><li>Records HSN codes and tax totals.</li><li>Lists your bills so you can prepare returns.</li></ul>
<h2>Which rates apply now?</h2><p>A revised structure took effect on 22 September 2025, built mainly around 5% and 18%, with 40% on specified goods and some supplies exempt. A few tobacco products were kept on their earlier rates at first. See the ${ext(RATE_FAQ, 'GST Council FAQ')} and confirm the rate for your own goods with your CA.</p>
<h2>What software cannot decide for you</h2><p>It cannot know the correct HSN code or rate for your goods unless you set it, and it does not make you compliant by itself.</p>
<h2>Do you need it?</h2><p>If you are GST registered and write bills by hand, it saves arithmetic and searching. If you are not registered, you must not collect GST, but billing software still keeps your sales and credit organised.</p>
<p>See how <a href="/gst-billing-software/">AzzInvoice handles GST billing</a>.</p>`,
  }),
  article('gst-invoice-vs-regular-invoice', {
    title: 'GST Invoice vs Regular Invoice: The Difference', description: 'Tax invoice, bill of supply and ordinary bill compared, with the details a GST tax invoice must carry.',
    h1: 'GST invoice vs regular invoice', lead: 'A GST tax invoice is issued by a registered seller and shows the tax charged. A bill without tax does not.',
    body: `<h2>Three documents people mix up</h2><table><thead><tr><th scope="col">Document</th><th scope="col">Who issues it</th><th scope="col">Shows GST?</th></tr></thead><tbody>
<tr><td>Tax invoice</td><td>Registered seller, for taxable supplies</td><td>Yes</td></tr><tr><td>Bill of supply</td><td>Registered seller under the composition scheme, or for exempt supplies</td><td>No</td></tr><tr><td>Ordinary bill or receipt</td><td>Unregistered seller</td><td>No</td></tr></tbody></table>
<h2>What a tax invoice carries</h2><ul><li>Seller’s name, address and GSTIN.</li><li>A serial number of up to 16 characters, unique in the financial year.</li><li>Date of issue.</li><li>Buyer’s details, with GSTIN if registered.</li><li>HSN code, description, quantity and value of goods.</li><li>Taxable value, tax rates and tax amounts.</li><li>Place of supply for inter-state sales, and whether reverse charge applies.</li><li>Signature or digital signature.</li></ul>
<p>This is a summary with conditions and exceptions left out. Read ${ext(RULE46, 'Rule 46')} and the ${ext(INVOICE_RULES, 'CBIC invoice rules')} before relying on it.</p>
<p>In AzzInvoice, a GST-registered shop’s bills include tax; shops set to “No GST” make bills without it.</p>`,
  }),
  article('choose-billing-software-small-business-india', {
    title: 'How to Choose Billing Software for a Small Shop', description: 'A practical checklist to test billing software before your shop depends on it.',
    h1: 'How to choose billing software for a small business in India', lead: 'Test your own daily tasks with real items before you commit. A long feature list matters less.',
    body: `<h2>1. Write down what you do daily</h2><p>Counter sales, B2B bills, credit, delivery, month-end export. Mark which you cannot work without.</p>
<h2>2. Check the deal-breakers</h2><ul><li>Do you need stock tracking or barcodes?</li><li>Are you required to issue e-invoices?</li><li>Does it have your units?</li><li>Does it print on your printer?</li></ul>
<h2>3. Run a one-day trial</h2><ol><li>Make five real bills.</li><li>Record a part payment.</li><li>Switch off the internet and bill again.</li><li>Export the data and open it.</li></ol>
<h2>4. Ask about your data</h2><p>Where it is stored, how to back it up, what happens if you change phones, and what it costs as you grow.</p>
<p>AzzInvoice suits shops that mainly need billing and credit tracking. It lacks stock, barcode and e-invoice features; see the <a href="/features/">feature list</a>.</p>`,
  }),
  article('common-billing-mistakes-small-businesses', {
    title: '7 Billing Mistakes Small Shops Should Avoid', description: 'Common billing slips, such as wrong state, reused numbers and unrecorded payments, and how to prevent each.',
    h1: 'Common billing mistakes small businesses should avoid', lead: 'Most are small slips that are easy to prevent at the time of billing and tedious to fix later.',
    body: `<h2>1. Wrong customer state</h2><p>It changes CGST and SGST into IGST, or the reverse. Check the first two digits of the GSTIN, which are the state code.</p>
<h2>2. Mistyped GSTIN</h2><p>Your buyer may not be able to match the invoice. Verify it when you first save the customer.</p>
<h2>3. Repeated or skipped invoice numbers</h2><p>Use one series per financial year, and be careful when two devices bill while offline.</p>
<h2>4. Old GST rates on saved items</h2><p>Rates were revised in September 2025. Review products saved before then.</p>
<h2>5. Credit noted only on paper</h2><p>Record each payment against its bill so the balance is never a matter of memory.</p>
<h2>6. No backup</h2><p>Keep a recent copy outside the phone you bill on.</p>
<h2>7. Leaving month end to the last day</h2><p>Look through the month’s bills early and send your CA the export with time to spare.</p>`,
  }),
]
