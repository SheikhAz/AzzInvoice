# AzzInvoice

**AzzInvoice** is a cross-platform **Flutter** billing and invoicing application built for small businesses, retailers, and distributors. It lets businesses create compliant **B2B GST tax invoices** as well as quick **simple (non-GST) bills** from mobile, tablet, or desktop.

---

## Key Features

- **GST & Simple Billing:** Switch effortlessly between **GST Tax Invoices** and **Simple Non-GST Bills** for any type of shop or distributor.
- **Smart GSTIN Lookup:** Validates 15-digit GSTINs locally and fetches official business details (legal name, trade name, address, state, and active/cancelled status) through a secure backend proxy with shared caching to keep lookup costs low.
- **Automatic Tax Engine:** Automatically splits tax into **CGST + SGST** for same-state billing or applies **IGST** for inter-state transactions based on state codes.
- **Customer Directory & Udhaar Ledger:** Save customers with private manual fields (such as phone numbers), view past invoices, and track **Paid**, **Partial**, and **Pending (`udhaar`)** balances.
- **Product Catalog:** Manage items with HSN codes, units, pack sizes, base prices, and GST slabs for fast billing.
- **PDF Invoices & Printing:** Preview, share, download, and print invoices in both **A4** and **Thermal** layouts with selectable PDF colour themes saved to the business profile.
- **GSTR-1 CSV Export:** Export monthly sales data to CSV for easy accounting and tax filing.
- **App Lock Security:** Protect business data with **PIN** or **Fingerprint** lock.
- **Offline-Friendly Storage:** Keeps invoices, customers, and products stored locally on-device for fast, uninterrupted day-to-day billing.
- **Accurate IST Dates:** Uses local Indian Standard Time (IST) so bills created between midnight and 5:30 AM always record the right date.
- **Adaptive UI & Themes:** Supports **Light**, **Dark**, and **System** modes with responsive navigation (bottom tabs on mobile, top tabs on tablet/desktop).

---

## Screens Included

- **Welcome & Auth:** Onboarding, login, and sign-up
- **Business Setup:** Shop profile, GSTIN, address, bank/UPI details, and invoice prefix
- **Home Dashboard:** Today's sales, monthly sales, GST collected, pending dues, and quick actions
- **Create Bill:** Bill type toggle, GSTIN lookup, line items, live tax calculation, and payment status
- **Invoice Preview:** A4 / Thermal preview with PDF download, share (WhatsApp & more), and print actions
- **Invoices History:** Search, filter, and manage past bills
- **Customers:** Directory, GST status re-verification, and credit ledger
- **Products:** Full catalog management with HSN codes and GST slabs
- **Settings:** Business profile switcher, PIN/Fingerprint lock, PDF colour theme picker, theme mode, and GSTR-1 export

---

## Getting Started

1. **Download the App:** Visit **[https://azz-invoice.vercel.app/](https://azz-invoice.vercel.app/)** to download and install the **AzzInvoice** Android application (or use the web version directly in your browser).
2. **Sign Up / Log In:** Open the app and create a new account or log in using your email or mobile number and password.
3. **Set Up Your Business:** Enter your shop details—business name, GSTIN (optional for non-GST shops), address, bank/UPI details, and invoice prefix.
4. **Secure the App (Optional):** Enable a **PIN** or **Fingerprint** lock to keep your business and billing records private.
5. **Save Customers & Products:** Add your regular customers and products (with HSN codes, units, and GST rates) once so future bills take only seconds to make.
6. **Create Bills (GST or Simple):** Choose between a **GST Tax Invoice** (with automatic CGST/SGST or IGST calculation) or a **Simple Non-GST Bill** whenever you bill a walk-in or registered customer.
7. **Preview, Share & Print:** Pick an **A4** or **Thermal** invoice template in your preferred colour theme, then share the PDF directly on **WhatsApp**, download it, or print it out.

---

## Links

- **Web App & Android Download:** [https://azz-invoice.vercel.app/](https://azz-invoice.vercel.app/)