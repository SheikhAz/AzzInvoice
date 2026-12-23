# AzzInvoice `v1.0.0`

**AzzInvoice** is a full-stack GST and simple billing application built for small businesses, retailers, and distributors. It enables businesses to generate compliant B2B **GST tax invoices** as well as quick **non-GST (simple) bills** across both mobile and web platforms.

---

## What It Does

AzzInvoice streamlines day-to-day invoicing by combining automatic tax calculations, GSTIN verification, customer and product management, app lock security, and pending payment (`udhaar`) tracking in one place. Whether a shop is billing a registered distributor or a walk-in customer, the app handles the entire workflow from creating the bill to sharing professional PDFs and exporting tax-ready reports.

---

## How to Use AzzInvoice

1. **Sign Up / Log In:** Create your account or log in to access your workspace.
2. **Set Up Business Details:** Enter your shop/business name, address, GSTIN (optional for non-GST shops), bank/UPI details, and invoice prefix.
3. **Set Up PIN or Fingerprint Lock:** Secure your billing data by enabling a quick PIN or biometric (fingerprint) app lock.
4. **Save Products & Customers (For Fast Billing):**
   - Add your **Products** once with HSN codes, units, prices, and GST slabs.
   - Add **Customers** (manually or via 15-digit **GSTIN auto-fill**) so you never have to retype their details.
5. **Create a Bill (GST or Simple):**
   - Toggle between **GST Tax Invoice** and **Simple Non-GST Bill**.
   - Pick a saved customer or enter a GSTIN to auto-fill details, then add items.
   - The app automatically splits tax into **CGST + SGST** (same state) or **IGST** (inter-state).
   - Mark the bill as **Paid**, **Partial**, or **Pending (`udhaar`)**.
6. **Choose Template, Share, Download or Print:**
   - Preview your bill in **A4** or **Thermal** layouts with selectable PDF colour themes.
   - Instantly **share via WhatsApp**, **download as PDF**, or **print directly** from the app.
7. **Track & Export:** Monitor daily sales and pending dues on the dashboard, and export monthly **GSTR-1 CSV** reports for easy tax filing.

---

## Key Features

- **GST & Non-GST Billing:** Easily switch between GST Tax Invoices and simple non-GST bills for any business type.
- **App Security (PIN & Fingerprint):** Protect business records and invoices with PIN and biometric lock support.
- **GSTIN Lookup & Validation:** Validates 15-digit GSTIN format and fetches official business details (legal name, trade name, address, state, and registration status) through a secure backend proxy with shared caching to minimize API calls and keep lookup costs low.
- **Automatic Tax Calculation:** Automatically splits tax into **CGST + SGST** for same-state transactions or applies **IGST** for inter-state billing based on state codes.
- **Customer Directory & Udhaar Tracking:** Save customers (with private manual fields like phone numbers), view billing history, and track paid, partial, and pending payments (`udhaar`).
- **Product Catalog:** Manage items with HSN codes, units, prices, and GST slabs for fast billing.
- **Invoice Templates, Sharing & Printing:** Choose from multiple PDF colour themes and **A4** / **Thermal** layouts, then **share on WhatsApp**, **download PDF**, or **print**.
- **GSTR-1 CSV Export:** Export monthly sales data in CSV format to simplify tax filing.
- **Multi-Business Ready:** Supports separate business profiles, invoice prefixes, bank/UPI details, and persistent settings across logins.
- **Light, Dark & System Mode:** Adaptive interface designed for comfortable use on mobile, tablet, and desktop screens.
- **Offline-Friendly Local Storage:** Keeps invoices, customers, and products accessible on-device for fast day-to-day billing.

---

## Benefits for Users

- **Saves Time:** Auto-filling customer details from a GSTIN and reusing saved products eliminates repetitive manual typing.
- **Reduces Billing Errors:** Automatic CGST/SGST vs. IGST calculation and local GSTIN format checks prevent costly mistakes on tax invoices.
- **Improves Cash Flow:** Built-in pending payment (`udhaar`) tracking makes it easy to monitor who owes money and record payments accurately.
- **Simplifies Tax Filing:** Organized invoice histories and GSTR-1 CSV exports reduce manual work for shop owners and accountants.
- **Cost-Efficient:** Shared backend GSTIN caching avoids repeated lookups for the same customer, keeping API usage low as more businesses join.

---

## Tech Stack (What We Used)

- **Mobile / Cross-Platform App:** Flutter (Dart), Riverpod, `go_router`, native PDF generation & printing
- **Web Frontend:** React, Vite, JavaScript
- **Backend API:** Python, Django, Django REST Framework (Token Authentication)
- **Database & Storage:** SQLite (backend), local on-device storage (client)
- **External Integration:** Backend-proxied GSTIN Verification API with configurable cache staleness (`GST_CACHE_DAYS`)
- **Typography & UI:** General Sans, Geist Mono (tabular figures), custom stroke icons, Light/Dark/System theming

---

## What's Included

- **Flutter Application (`AzzInvoice_Application`):** Cross-platform billing app covering onboarding, login/signup, business setup, PIN/fingerprint lock, dashboard, bill creation, invoice preview, history, customers, products, and settings.
- **React Web Frontend (`frontend/AzzInvoie`):** Complete web interface for billing, customer/product management, and invoice export.
- **Django Backend (`backend`):** Centralized API for user authentication, business profile management, and cached GSTIN lookup.

---

## Version

**Current Release:** `v1.0.0`