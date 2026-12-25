import { A, go } from '../lib/router'
import { fmtDate, inr, statusOf, dueOf, STATUS_LABEL } from '../lib/gst'
import { Tag, Menu } from './ui'
import { isMine } from '../lib/device'

export function InvoiceTable({ invoices, actions, showCustomer = true }) {
  return (
    <table className="tbl tbl--stack tbl--plain">
      <thead>
        <tr><th scope="col">Invoice</th>{showCustomer && <th scope="col">Customer</th>}<th scope="col">Date</th><th scope="col">Type</th><th scope="col" className="r">Amount</th><th scope="col">Status</th>{actions && <th scope="col"><span className="visually-hidden">Actions</span></th>}</tr>
      </thead>
      <tbody>
        {invoices.map((inv) => {
          const st = statusOf(inv)
          return (
            <tr key={inv.id}>
              <td data-label="Invoice" className="tbl__main"><A to={`/invoice/${inv.id}`} className="tbl__link fig">{inv.number}</A></td>
              {showCustomer && <td data-label="Customer" className="tbl__cust">{inv.customer.tradeName || inv.customer.legalName}</td>}
              <td data-label="Date">{fmtDate(inv.date)}</td>
              <td data-label="Type"><Tag tone={inv.mode === 'gst' ? 'gst' : undefined}>{inv.mode === 'gst' ? 'GST' : 'Simple'}</Tag></td>
              <td data-label="Amount" className="r fig tbl__amt">{inr(inv.calc.grand)}</td>
              <td data-label="Status"><Tag tone={st}>{STATUS_LABEL[st]}</Tag>{st === 'partial' && <span className="tbl__due fig"> due {inr(dueOf(inv))}</span>}</td>
              {actions && <td className="tbl__act">{actions(inv)}</td>}
            </tr>
          )
        })}
      </tbody>
    </table>
  )
}

export const RowMenu = ({ inv, onDuplicate, onEdit, onPaid, onDelete }) => (
  <Menu label={`Actions for ${inv.number}`} items={[
    { label: 'Open', icon: 'file', run: () => go(`/invoice/${inv.id}`) },
    ...(isMine(inv) ? [
      { label: 'Duplicate', icon: 'copy', run: () => onDuplicate(inv) },
      { label: 'Edit', icon: 'edit', run: () => onEdit(inv) },
      ...(statusOf(inv) !== 'paid' ? [{ label: 'Mark paid', icon: 'check', run: () => onPaid(inv) }] : []),
      { label: 'Delete', icon: 'trash', run: () => onDelete(inv) },
    ] : []),
  ]} />
)
