import { fmtDate, inr, amountInWords, STATES, qtyFmt, paidOf, dueOf, hasTax } from './gst'

// band = the dark colour (header, balance bar, footer); accent = the light colour (table heads, text on the band).
export const PDF_THEMES = [
  { id: 'green', name: 'Green and yellow', band: [0, 102, 58], accent: [255, 232, 122] },
  { id: 'graphite', name: 'Black and grey', band: [34, 34, 34], accent: [214, 214, 214] },
  { id: 'navy', name: 'Navy and gold', band: [20, 40, 80], accent: [232, 196, 104] },
  { id: 'maroon', name: 'Maroon and cream', band: [110, 24, 40], accent: [248, 226, 200] },
  { id: 'blue', name: 'Royal blue and sky', band: [23, 78, 140], accent: [190, 224, 250] },
  { id: 'teal', name: 'Teal and mint', band: [14, 96, 100], accent: [178, 236, 222] },
]
const INK = [25, 25, 25]
const GREY = [105, 105, 105]
const LINE = [208, 208, 208]
// blend a colour with white; t = share of the colour kept
const tint = (rgb, t) => rgb.map((v) => Math.round(255 - (255 - v) * t))

export async function buildInvoicePdf(inv, biz) {
  const [{ jsPDF }, { default: autoTable }] = await Promise.all([import('jspdf'), import('jspdf-autotable')])
  const doc = new jsPDF({ unit: 'mm', format: 'a4' })
  const W = doc.internal.pageSize.getWidth()
  const H = doc.internal.pageSize.getHeight()
  const L = 12
  const R = W - L
  const CW = R - L // content width
  const FOOT = 12 // footer band height
  const gst = hasTax(inv)
  const k = inv.calc
  const c = inv.customer
  const paid = paidOf(inv)
  const due = Math.max(0, dueOf(inv)) < 0.005 ? 0 : dueOf(inv) // fully paid shows exactly 0.00
  const T = PDF_THEMES.find((t) => t.id === biz.pdfTheme) || PDF_THEMES[0]
  const BAND = T.band
  const ACC = T.accent
  const SOFT = tint(ACC, 0.35)
  const status = due <= 0 ? 'PAID' : paid > 0 ? 'PARTLY PAID' : 'PAYMENT PENDING'

  const lines = (txt, w) => doc.splitTextToSize(String(txt), w)

  // ---------- header band ----------
  const HB = 38
  doc.setFillColor(...BAND).rect(0, 0, W, HB, 'F')
  doc.setFillColor(...ACC).rect(0, HB, W, 1.2, 'F')
  doc.setTextColor(...ACC).setFont('helvetica', 'bold').setFontSize(19).text(String(biz.name || '').toUpperCase(), L, 15)
  doc.setFont('helvetica', 'normal').setFontSize(9)
  const head = [biz.address, biz.gstin && `GSTIN: ${biz.gstin}`, [biz.phone && `Mobile: ${biz.phone}`, biz.email].filter(Boolean).join('   |   ')].filter(Boolean)
  let hy = 21.5
  head.forEach((t) => lines(t, 120).forEach((ln) => { doc.text(ln, L, hy); hy += 4.6 }))
  doc.setFont('helvetica', 'bold').setFontSize(24).text(gst ? 'TAX INVOICE' : 'BILL', R, 17, { align: 'right' })
  doc.setFont('helvetica', 'normal').setFontSize(8.5).text(status, R, 25, { align: 'right' })

  // ---------- bill to (left box) + invoice facts (right box) ----------
  const bt = HB + 8
  const gap = 6
  const bw = (CW - gap) / 2
  const rx = L + bw + gap
  const pad = 4

  const cl = []
  const name = lines(c.legalName || '', bw - 2 * pad)
  const sub = [
    c.tradeName && c.tradeName !== c.legalName ? `Trade name: ${c.tradeName}` : '',
    c.address,
    c.gstin && `GSTIN: ${c.gstin}`,
    c.stateCode && `State: ${c.stateCode} ${STATES[c.stateCode] || ''}`,
    c.phone && `Phone: ${c.phone}`,
  ].filter(Boolean)
  doc.setFont('helvetica', 'normal').setFontSize(9)
  sub.forEach((t) => lines(t, bw - 2 * pad).forEach((ln) => cl.push(ln)))

  const facts = [['Invoice No', String(inv.number)], ['Invoice Date', fmtDate(inv.date)]]
  if (gst && c.stateCode) facts.push(['Place of Supply', `${c.stateCode} ${STATES[c.stateCode] || ''}`])
  if (inv.vehicle) facts.push(['Vehicle', inv.vehicle])
  facts.push(['Status', status.charAt(0) + status.slice(1).toLowerCase()])

  const leftH = 9 + name.length * 4.8 + cl.length * 4.4 + 4
  const rightH = 5 + facts.length * 6.6 + 2
  const boxH = Math.max(leftH, rightH, 30)

  doc.setDrawColor(...LINE).setLineWidth(0.25)
  doc.setFillColor(...SOFT).roundedRect(L, bt, bw, boxH, 1.5, 1.5, 'FD')
  doc.setFillColor(255, 255, 255).roundedRect(rx, bt, bw, boxH, 1.5, 1.5, 'FD')

  // left box content
  doc.setTextColor(...BAND).setFont('helvetica', 'bold').setFontSize(8).text('BILL TO', L + pad, bt + 6)
  let ly = bt + 11.5
  doc.setTextColor(...INK).setFont('helvetica', 'bold').setFontSize(10.5)
  name.forEach((ln) => { doc.text(ln, L + pad, ly); ly += 4.8 })
  doc.setFont('helvetica', 'normal').setFontSize(9)
  cl.forEach((ln) => { doc.text(ln, L + pad, ly); ly += 4.4 })

  // right box content: label left, value right, thin dividers
  facts.forEach(([a, b], i) => {
    const fy = bt + 8 + i * 6.6
    const strong = i === 0
    doc.setFont('helvetica', 'normal').setFontSize(9).setTextColor(...GREY).text(a, rx + pad, fy)
    doc.setFont('helvetica', 'bold').setFontSize(strong ? 11.5 : 9).setTextColor(...INK)
    doc.text(lines(b, bw - 2 * pad - 32)[0], rx + bw - pad, fy, { align: 'right' })
    if (i < facts.length - 1) doc.setDrawColor(...LINE).setLineWidth(0.15).line(rx + pad, fy + 2.4, rx + bw - pad, fy + 2.4)
  })

  let y = bt + boxH + 7

  // ---------- items table (full width) ----------
  const split = (r) => (k.inter ? `IGST ${r}%` : `CGST ${r / 2}% + SGST ${r / 2}%`)
  const rates = [...new Set(k.lines.map((l) => Number(l.gstRate)))]
  const rateTag = (label, div = 1) => (rates.length === 1 ? `${label} @ ${rates[0] / div}%` : label)

  const headRow = gst
    ? [['#', 'Description', 'HSN', 'Qty', 'Rate', 'Disc %', 'Taxable', 'GST %', 'Amount']]
    : [['#', 'Description', 'Qty', 'Rate', 'Disc %', 'Amount']]
  const body = k.lines.map((l, i) => {
    const nm = `${l.name}${l.pack ? `  (${l.pack} ${l.unit})` : ''}${gst ? `\nGST ${l.gstRate}% (${split(Number(l.gstRate))})` : ''}`
    return gst
      ? [i + 1, nm, l.hsn || '', qtyFmt(l.qty), inr(l.rate), l.discount || 0, inr(l.taxable), l.gstRate, inr(l.amount)]
      : [i + 1, nm, qtyFmt(l.qty), inr(l.rate), l.discount || 0, inr(l.taxable)]
  })
  const right = gst ? [3, 4, 5, 6, 7, 8] : [2, 3, 4, 5]
  const center = gst ? [0, 2] : [0]
  const colW = gst
    ? { 0: 9, 1: 'auto', 2: 18, 3: 13, 4: 22, 5: 14, 6: 24, 7: 14, 8: 26 }
    : { 0: 10, 1: 'auto', 2: 18, 3: 28, 4: 18, 5: 32 }
  autoTable(doc, {
    startY: y, head: headRow, body, theme: 'plain', margin: { left: L, right: L, bottom: FOOT + 6 }, tableWidth: CW,
    styles: { fontSize: 9, cellPadding: { top: 2.6, bottom: 2.6, left: 2, right: 2 }, textColor: INK, valign: 'middle' },
    headStyles: { fillColor: BAND, textColor: ACC, fontStyle: 'bold', fontSize: 8.5 },
    bodyStyles: { lineWidth: { bottom: 0.1 }, lineColor: LINE },
    alternateRowStyles: { fillColor: [248, 248, 248] },
    columnStyles: Object.fromEntries(Object.entries(colW).map(([i, w]) => [i, { cellWidth: w, halign: right.includes(+i) ? 'right' : center.includes(+i) ? 'center' : 'left' }])),
    didParseCell: (d) => {
      if (d.section === 'head') d.cell.styles.halign = right.includes(d.column.index) ? 'right' : center.includes(d.column.index) ? 'center' : 'left'
    },
  })
  y = doc.lastAutoTable.finalY + 7

  // keep totals + words + signature together on one page
  if (y > H - FOOT - 95) { doc.addPage(); y = 18 }
  const top = y

  // ---------- right column: totals ----------
  const tw = 88
  const tx = R - tw
  const rows = [['Subtotal', inr(k.gross)]]
  if (k.discount > 0) rows.push(['Discount', `- ${inr(k.discount)}`])
  if (gst) {
    rows.push(['Taxable value', inr(k.taxable)])
    if (k.inter) rows.push([rateTag('IGST'), inr(k.igst)])
    else rows.push([rateTag('CGST', 2), inr(k.cgst)], [rateTag('SGST', 2), inr(k.sgst)])
  }
  if (k.roundOff) rows.push(['Round off', `${k.roundOff > 0 ? '+ ' : '- '}${inr(Math.abs(k.roundOff))}`])
  rows.push(['Total', `Rs. ${inr(k.grand)}`])
  // One row for each payment, with the date it was received.
  for (const p of inv.payments || []) rows.push([`Paid${p.date ? ` (${fmtDate(p.date)})` : ''}`, `Rs. ${inr(p.amount)}`])
  autoTable(doc, {
    startY: top, body: rows, theme: 'plain', tableWidth: tw, margin: { left: tx },
    styles: { fontSize: 9.5, cellPadding: { top: 1.8, bottom: 1.8, left: 2, right: 2 }, textColor: INK },
    columnStyles: { 0: { halign: 'left', textColor: GREY }, 1: { halign: 'right' } },
    didParseCell: (d) => {
      if (d.row.raw[0] === 'Total') {
        d.cell.styles.fontStyle = 'bold'; d.cell.styles.fontSize = 10.5; d.cell.styles.textColor = INK
        d.cell.styles.lineWidth = { top: 0.3 }; d.cell.styles.lineColor = [150, 150, 150]
      }
    },
  })
  let ty = doc.lastAutoTable.finalY + 3

  // balance due bar
  doc.setFillColor(...BAND).roundedRect(tx, ty, tw * 0.5, 11, 5.5, 5.5, 'F').rect(tx + 8, ty, tw * 0.5 - 8, 11, 'F')
  doc.setFillColor(...ACC).rect(tx + tw * 0.5, ty, tw * 0.5, 11, 'F')
  doc.setFont('helvetica', 'bold').setFontSize(10).setTextColor(...ACC).text('Balance Due', tx + tw * 0.5 - 4, ty + 7.2, { align: 'right' })
  doc.setTextColor(...BAND).setFontSize(12).text(`Rs. ${inr(due)}`, R - 3, ty + 7.3, { align: 'right' })
  ty += 11

  // ---------- left column: words, HSN summary, payment details ----------
  const lw = tx - L - 8
  let ly2 = top
  doc.setTextColor(...BAND).setFont('helvetica', 'bold').setFontSize(8).text('AMOUNT IN WORDS', L, ly2 + 3)
  doc.setTextColor(...INK).setFont('helvetica', 'normal').setFontSize(9.5)
  const wl = lines(amountInWords(k.grand), lw)
  doc.text(wl, L, ly2 + 8.5)
  ly2 += 8.5 + wl.length * 4.6 + 5

  if (gst && k.hsn.length) {
    doc.setTextColor(...BAND).setFont('helvetica', 'bold').setFontSize(8).text('TAX SUMMARY (HSN)', L, ly2 + 3)
    autoTable(doc, {
      startY: ly2 + 5, margin: { left: L }, tableWidth: lw, theme: 'plain',
      head: [['HSN', 'Taxable', k.inter ? 'IGST' : 'CGST + SGST']],
      body: k.hsn.map((h) => [`${h.hsn} @ ${h.rate}%`, inr(h.taxable), inr(h.igst + h.cgst + h.sgst)]),
      styles: { fontSize: 8.5, cellPadding: 1.6, textColor: INK },
      headStyles: { fillColor: SOFT, textColor: BAND, fontStyle: 'bold' },
      bodyStyles: { lineWidth: { bottom: 0.1 }, lineColor: LINE },
      columnStyles: { 1: { halign: 'right' }, 2: { halign: 'right' } },
      didParseCell: (d) => { if (d.section === 'head' && d.column.index > 0) d.cell.styles.halign = 'right' },
    })
    ly2 = doc.lastAutoTable.finalY + 6
  }
  if (biz.showBank && (biz.bank?.account || biz.upi)) {
    const bl = [
      biz.bank?.holder && ['A/c holder', biz.bank.holder],
      biz.bank?.bank && ['Bank', biz.bank.bank],
      biz.bank?.account && ['A/c no.', biz.bank.account],
      biz.bank?.ifsc && ['IFSC', biz.bank.ifsc],
      biz.upi && ['UPI', biz.upi],
    ].filter(Boolean)
    const bh = 9 + bl.length * 4.6
    doc.setDrawColor(...LINE).setLineWidth(0.25).setFillColor(...SOFT).roundedRect(L, ly2, lw, bh, 1.5, 1.5, 'FD')
    doc.setTextColor(...BAND).setFont('helvetica', 'bold').setFontSize(8).text('PAYMENT DETAILS', L + 3.5, ly2 + 5.5)
    bl.forEach(([a, b], i) => {
      const by = ly2 + 10.5 + i * 4.6
      doc.setFont('helvetica', 'normal').setFontSize(8.5).setTextColor(...GREY).text(a, L + 3.5, by)
      doc.setFont('helvetica', 'bold').setTextColor(...INK).text(String(b), L + 24, by)
    })
    ly2 += bh + 4
  }

  // ---------- signatory (right, under totals) ----------
  let sy = Math.max(ty, ly2) + 14
  if (sy > H - FOOT - 28) { doc.addPage(); sy = 30 }
  doc.setFont('helvetica', 'bold').setFontSize(9).setTextColor(...GREY).text(`For ${String(biz.name || '').toUpperCase()}`, R, sy, { align: 'right' })
  doc.setDrawColor(...GREY).setLineWidth(0.25).line(R - 56, sy + 15, R, sy + 15)
  doc.setFont('helvetica', 'bold').setTextColor(...INK).text('Authorized Signatory', R, sy + 20, { align: 'right' })
  doc.setFont('helvetica', 'normal').setFontSize(8).setTextColor(...GREY).text('Thank you for your business.', L, sy + 20)

  // ---------- footer band + page numbers on every page ----------
  const pages = doc.getNumberOfPages()
  for (let p = 1; p <= pages; p++) {
    doc.setPage(p)
    doc.setFillColor(...BAND).rect(0, H - FOOT, W, FOOT, 'F')
    doc.setFont('helvetica', 'normal').setFontSize(8).setTextColor(...ACC)
    doc.text('This is a computer generated invoice.', L, H - 4.6)
    doc.text(`Invoice ${inv.number}   |   Page ${p} of ${pages}`, R, H - 4.6, { align: 'right' })
  }
  return doc
}

export const invoiceFileName = (inv) => `Invoice ${inv.number.replace(/[^0-9A-Za-z.-]+/g, '-')}.pdf`