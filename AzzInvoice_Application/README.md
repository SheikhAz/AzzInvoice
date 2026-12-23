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
- **Offline-Friendly Storage:** Keeps invoices, customers, and products stored locally on-device for fast, uninterrupted day-to-day billing.
- **Accurate IST Dates:** Uses local Indian Standard Time (IST) so bills created between midnight and 5:30 AM always record the right date.
- **Adaptive UI & Themes:** Supports **Light**, **Dark**, and **System** modes with responsive navigation (bottom tabs on mobile, top tabs on tablet/desktop).

---

## Screens Included

- **Welcome & Auth:** Onboarding, login, and sign-up
- **Business Setup:** Shop profile, GSTIN, address, bank/UPI details, and invoice prefix
- **Home Dashboard:** Today's sales, monthly sales, GST collected, pending dues, and quick actions
- **Create Bill:** Bill type toggle, GSTIN lookup, line items, live tax calculation, and payment status
- **Invoice Preview:** A4 / Thermal preview with PDF download, share, and print actions
- **Invoices History:** Search, filter, and manage past bills
- **Customers:** Directory, GST status re-verification, and credit ledger
- **Products:** Full catalog management with HSN codes and GST slabs
- **Settings:** Business profile switcher, PDF colour theme picker, theme mode, and GSTR-1 export

---

## Tech Stack

- **Framework:** Flutter (Dart)
- **State Management:** Riverpod
- **Navigation:** `go_router`
- **PDF & Printing:** Native Flutter PDF generation (`pdf` & `printing`)
- **Local Storage:** Platform-aware on-device storage (mobile & web)
- **Backend API:** Django REST Framework (Token Authentication, business profile sync, and cached GSTIN lookup)
- **Typography:** General Sans & Geist Mono (tabular figures) with custom stroke icons

---

## Getting Started

1. Ensure the **Flutter SDK** is installed.
2. Fetch dependencies:
   ```bash
   flutter pub get