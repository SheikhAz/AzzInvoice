# AzzInvoice — React Web Frontend

The **AzzInvoice** web frontend is a fast, responsive **React + Vite** billing and invoicing application designed for small businesses, retailers, and distributors. It allows shops to create compliant **B2B GST tax invoices** and quick **simple (non-GST) bills** directly from the browser.

---

## Features

- **GST & Simple Billing:** Switch seamlessly between **GST Tax Invoices** and **Simple Non-GST Bills** for any business type.
- **GSTIN Lookup & Caching:** Validates 15-digit GSTIN format locally and fetches official business details (legal name, trade name, address, state, and registration status) through the Django backend proxy, with local caching (`gstCache.js`) to minimize repeat API calls.
- **Automatic Tax Engine:** Automatically splits tax into **CGST + SGST** for same-state transactions or applies **IGST** for inter-state billing based on state codes.
- **Customer Directory & Udhaar Ledger:** Save customers with private manual fields (such as phone numbers), review past bills, and track **Paid**, **Partial**, and **Pending (`udhaar`)** balances.
- **Product Catalog:** Manage items with HSN codes, units, pack sizes, base prices, and GST slabs for fast invoice creation.
- **Invoice Preview, Print & PDF:** View invoices in **A4** or **Thermal** layouts, print directly from the browser, and download/share banded PDF invoices in selectable colour themes.
- **GSTR-1 CSV Export:** Export monthly sales data as CSV for easy accounting and tax filing.
- **Light, Dark & System Mode:** Adaptive theming built with custom CSS design tokens (`tokens.css`) and **General Sans** / **Geist Mono** (tabular figures) typography.
- **Demo Mode Included:** Built-in sample data (`demoSeed.js` & `sample.js`) lets you preview and test every screen immediately without a live server.

---

## Project Structure

```text
frontend/my-app/
├── index.html
├── package.json
├── .env.example
└── src/
    ├── main.jsx              # Entry point
    ├── App.jsx               # Root router & layout
    ├── store.jsx             # Global state & backup-friendly JSON store
    ├── tokens.css            # Light/Dark design tokens (colours, spacing, radii)
    ├── base.css              # Base typography & resets
    ├── app.css               # Component & print styles
    ├── cotton.svg / felt.svg # Surface texture assets
    ├── components/
    │   ├── Shell.jsx         # Responsive navigation shell (top tabs / bottom tabs)
    │   ├── GstinLookup.jsx   # GSTIN input, format validation & status warnings
    │   ├── InvoiceSheet.jsx  # Printable A4 / Thermal invoice layout
    │   ├── InvoiceTable.jsx  # Responsive invoice & line-item table
    │   ├── Modal.jsx         # Blurred modal / bottom-sheet wrapper
    │   └── ui.jsx            # Shared buttons, fields, badges, toasts & 25 custom SVG icons
    ├── lib/
    │   ├── api.js            # Fetch wrapper for the Django backend
    │   ├── services.js       # API service helpers
    │   ├── gst.js            # GSTIN regex & CGST/SGST/IGST calculations
    │   ├── gstCache.js       # Local GSTIN cache helper
    │   ├── pdf.js            # Banded PDF generator
    │   ├── router.js         # Client-side routing
    │   ├── theme.js          # Light / Dark / System theme manager
    │   ├── demoSeed.js       # Demo seed data
    │   └── sample.js         # Sample invoices, customers & products
    └── screens/
        ├── Entry.jsx         # Login, sign-up & onboarding
        ├── Home.jsx          # Sales summary, GST collected, pending dues & quick actions
        ├── BillNew.jsx       # Create GST / Simple bill with live tax breakdown
        ├── Preview.jsx       # A4 / Thermal invoice preview, PDF download, share & print
        ├── Invoices.jsx      # Search, filter & manage past bills
        ├── Customers.jsx     # Customer directory, GST status refresh & udhaar ledger
        ├── Products.jsx      # Catalog management (HSN codes, units & GST slabs)
        └── Settings.jsx      # Business profile, invoice prefix, bank/UPI, PDF themes & GSTR-1 export
```

---

## Tech Stack

- **Framework:** React + Vite (JavaScript)
- **Styling:** Custom CSS design tokens (`tokens.css`, `base.css`, `app.css`) with print media support
- **State Management:** React Context (`store.jsx`)
- **Routing:** Lightweight client-side router (`lib/router.js`)
- **PDF & Printing:** Client-side PDF generation (`lib/pdf.js`) + browser print styles
- **Typography:** General Sans (400/500/600) & Geist Mono (400, tabular figures)
- **Backend API:** Django REST Framework (Token Authentication, business profiles, and cached GSTIN lookup)

---

## Getting Started

### 1. Install Dependencies
```bash
npm install
```

### 2. Environment Variables
Copy `.env.example` to `.env` and set your Django backend URL:
```env
VITE_API_URL=http://127.0.0.1:8000
```

### 3. Run Locally
```bash
npm run dev
```

### 4. Build for Production
```bash
npm run build
```

Preview the production build locally:
```bash
npm run preview
```

---

## Notes

- **Security:** Third-party GST verification API keys are **never** stored in the React frontend. All live GSTIN lookups go through the Django backend proxy.
- **Privacy:** Only provider-confirmed business details are cached in the shared backend GST directory. Manually entered fields (such as phone numbers and pending credit/`udhaar`) stay private to each business.