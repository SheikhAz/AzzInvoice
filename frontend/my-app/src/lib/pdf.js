import { fmtDate, inr, amountInWords, STATES, qtyFmt, paidOf, dueOf } from './gst'

// Green and yellow GST invoice, built as a real PDF (text, not a screenshot).
// Download only: the on-screen preview is a different component. jsPDF's built-in fonts have no rupee glyph, so amounts read "Rs.".
const GREEN = [0, 102, 58]
const YELLOW = [255, 232, 122]
const INK = [25, 25, 25]
const GREY = [110, 110, 110]

export async function buildInvoicePdf(inv, biz) {
  const [{ jsPDF }, { default: autoTable }] = await Promise.all([import('jspdf'), import('jspdf-autotable')])
  const doc = new jsPDF({ unit: 'mm', format: 'a4' })
  const W = doc.internal.pageSize.getWidth()
  const H = doc.internal.pageSize.getHeight()
  const L = 14
  const R = W - L
  const gst = inv.mode === 'gst'
  const k = inv.calc
  const c = inv.customer
  const paid = paidOf(inv)
  const due = dueOf(inv)

  // header band
  doc.setFillColor(...GREEN).rect(0, 0, W, 42, 'F')
  doc.setTextColor(...YELLOW).setFont('helvetica', 'bold').setFontSize(14).text(biz.name, L, 13)
  doc.setFont('helvetica', 'normal').setFontSize(9)
  const head1 = [biz.address, biz.gstin && `GSTIN: ${biz.gstin}`, biz.phone && `Mobile: ${biz.phone}`, biz.email].filter(Boolean)
  let hy = 19
  head1.forEach((t) => { doc.splitTextToSize(String(t), 105).forEach((ln) => { doc.text(ln, L, hy); hy += 4.4 }) })
  doc.setFont('helvetica', 'bold').setFontSize(22).text(gst ? 'TAX INVOICE' : 'BILL', R, 26, { align: 'right' })

  // bill to (left) and invoice facts (right)
  let y = 54
  doc.setTextColor(...INK).setFont('helvetica', 'bold').setFontSize(10).text('Bill To', L, y)
  doc.setFont('helvetica', 'normal').setFontSize(9)
  const cl = [c.legalName, c.tradeName && c.tradeName !== c.legalName ? `(${c.tradeName})` : '', c.address, c.gstin && `GSTIN: ${c.gstin}`, c.stateCode && `State: ${c.stateCode} ${STATES[c.stateCode] || ''}`, c.phone && `Phone: ${c.phone}`].filter(Boolean)
  let ly = y + 5
  cl.forEach((t) => { doc.splitTextToSize(String(t), 95).forEach((ln) => { doc.text(ln, L, ly); ly += 4.4 }) })

  doc.setFont('helvetica', 'bold').setFontSize(12).text('Invoice No :', 118, y)
  doc.text(String(inv.number), R, y, { align: 'right' })
  doc.setFont('helvetica', 'normal').setFontSize(9)
  const facts = [['Invoice Date :', fmtDate(inv.date)]]
  if (gst && c.stateCode) facts.push(['Place of Supply :', `${c.stateCode} ${STATES[c.stateCode] || ''}`])
  if (inv.vehicle) facts.push(['Vehicle :', inv.vehicle])
  facts.push(['Status :', due <= 0 ? 'Paid' : paid > 0 ? 'Partly paid' : 'Payment pending'])
  facts.forEach(([a, b], i) => { doc.text(a, 150, y + 6 + i * 5, { align: 'right' }); doc.text(String(b), R, y + 6 + i * 5, { align: 'right' }) })
  y = Math.max(ly, y + 6 + facts.length * 5) + 4

  // items
  const headRow = gst ? [['Sl.', 'Description', 'HSN', 'Qty', 'Rate', 'Disc %', 'Taxable', 'GST %', 'Amount']] : [['Sl.', 'Description', 'Qty', 'Rate', 'Disc %', 'Amount']]
  const body = k.lines.map((l, i) => {
    const name = `${l.name}${l.pack ? `  ${l.pack} ${l.unit}` : ''}`
    return gst
      ? [i + 1, name, l.hsn || '', qtyFmt(l.qty), inr(l.rate), l.discount || 0, inr(l.taxable), l.gstRate, inr(l.amount)]
      : [i + 1, name, qtyFmt(l.qty), inr(l.rate), l.discount || 0, inr(l.taxable)]
  })
  const right = gst ? [3, 4, 5, 6, 7, 8] : [2, 3, 4, 5]
  autoTable(doc, {
    startY: y, head: headRow, body, theme: 'plain', margin: { left: L, right: L },
    styles: { fontSize: 8.5, cellPadding: 1.8, textColor: INK },
    headStyles: { fillColor: YELLOW, textColor: GREEN, fontStyle: 'bold' },
    bodyStyles: { lineWidth: { bottom: 0.1 }, lineColor: [200, 200, 200] },
    columnStyles: Object.fromEntries(right.map((i) => [i, { halign: 'right' }])),
    didParseCell: (d) => { if (d.section === 'head' && right.includes(d.column.index)) d.cell.styles.halign = 'right' },
  })
  y = doc.lastAutoTable.finalY + 6
  if (y > H - 110) { doc.addPage(); y = 20 }
  const top = y

  // right column: totals
  const tw = 84
  const tx = R - tw
  const rows = [['Subtotal', inr(k.gross)]]
  if (k.discount > 0) rows.push(['Discount', `- ${inr(k.discount)}`])
  if (gst) {
    rows.push(['Taxable value', inr(k.taxable)])
    if (k.inter) rows.push(['IGST', inr(k.igst)])
    else rows.push(['CGST', inr(k.cgst)], ['SGST', inr(k.sgst)])
  }
  if (k.roundOff) rows.push(['Round off', `${k.roundOff > 0 ? '+ ' : '- '}${inr(Math.abs(k.roundOff))}`])
  rows.push(['Total', `Rs. ${inr(k.grand)}`])
  if (paid > 0) rows.push([`Paid${inv.payments?.[0]?.date ? ` (${fmtDate(inv.payments[0].date)})` : ''}`, `Rs. ${inr(paid)}`])
  autoTable(doc, {
    startY: top, body: rows, theme: 'plain', tableWidth: tw, margin: { left: tx },
    styles: { fontSize: 9, cellPadding: 1.5, textColor: INK },
    columnStyles: { 0: { halign: 'right' }, 1: { halign: 'right' } },
    didParseCell: (d) => { if (d.row.raw[0] === 'Total') { d.cell.styles.fontStyle = 'bold'; d.cell.styles.lineWidth = { top: 0.2 }; d.cell.styles.lineColor = [160, 160, 160] } },
  })
  let ty = doc.lastAutoTable.finalY + 3

  // balance due bar
  doc.setFillColor(...GREEN).roundedRect(tx, ty, tw * 0.55, 10, 5, 5, 'F').rect(tx + 8, ty, tw * 0.55 - 8, 10, 'F')
  doc.setFillColor(...YELLOW).rect(tx + tw * 0.55, ty, tw * 0.45, 10, 'F')
  doc.setFont('helvetica', 'bold').setFontSize(10).setTextColor(...YELLOW).text(due > 0 ? 'Balance Due' : 'Balance', tx + tw * 0.55 - 3, ty + 6.6, { align: 'right' })
  doc.setTextColor(...GREEN).setFontSize(11).text(`Rs. ${inr(due)}`, R - 2, ty + 6.7, { align: 'right' })
  ty += 10

  // left column: HSN summary and pay-to
  let ly2 = top
  if (gst && k.hsn.length) {
    doc.setTextColor(...INK).setFont('helvetica', 'bold').setFontSize(9).text('Tax summary (HSN)', L, ly2 + 3)
    autoTable(doc, {
      startY: ly2 + 5, margin: { left: L }, tableWidth: 88, theme: 'plain',
      head: [['HSN', 'Taxable', k.inter ? 'IGST' : 'CGST + SGST']],
      body: k.hsn.map((h) => [`${h.hsn} @ ${h.rate}%`, inr(h.taxable), inr(h.igst + h.cgst + h.sgst)]),
      styles: { fontSize: 8, cellPadding: 1.3, textColor: INK },
      headStyles: { fillColor: YELLOW, textColor: GREEN, fontStyle: 'bold' },
      columnStyles: { 1: { halign: 'right' }, 2: { halign: 'right' } },
      didParseCell: (d) => { if (d.section === 'head' && d.column.index > 0) d.cell.styles.halign = 'right' },
    })
    ly2 = doc.lastAutoTable.finalY + 5
  }
  if (biz.showBank && (biz.bank?.account || biz.upi)) {
    doc.setTextColor(...INK).setFont('helvetica', 'bold').setFontSize(9).text('Payment Instructions', L, ly2 + 3)
    doc.setFont('helvetica', 'normal').setTextColor(...GREY)
    const bl = [biz.bank.holder, biz.bank.bank, biz.bank.account && `A/c ${biz.bank.account}`, biz.bank.ifsc && `IFSC ${biz.bank.ifsc}`, biz.upi && `UPI ${biz.upi}`].filter(Boolean)
    bl.forEach((t, i) => doc.text(String(t), L, ly2 + 8 + i * 4.3))
    ly2 += 8 + bl.length * 4.3
  }

  // words and signatory
  y = Math.max(ty, ly2) + 8
  if (y > H - 50) { doc.addPage(); y = 20 }
  doc.setTextColor(...INK).setFont('helvetica', 'bold').setFontSize(9).text('Amount in words', L, y)
  doc.setFont('helvetica', 'normal').text(doc.splitTextToSize(amountInWords(k.grand), W - 2 * L), L, y + 4.5)
  y += 22
  doc.setFont('helvetica', 'normal').setFontSize(9).setTextColor(...GREY).text(`For ${biz.name}`, R, y, { align: 'right' })
  doc.setDrawColor(...GREY).line(R - 52, y + 14, R, y + 14)
  doc.setFont('helvetica', 'bold').setTextColor(...INK).text('Authorized Signatory', R, y + 19, { align: 'right' })

  // footer band on every page
  const pages = doc.getNumberOfPages()
  for (let p = 1; p <= pages; p++) { doc.setPage(p); doc.setFillColor(...GREEN).rect(0, H - 6, W, 6, 'F') }
  return doc
}

export const invoiceFileName = (inv) => `Invoice ${inv.number.replace(/[^0-9A-Za-z.-]+/g, '-')}.pdf`