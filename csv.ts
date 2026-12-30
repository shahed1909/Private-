import { paymentOf, type StoreOrder } from './data';

const columns: Array<[string, (order: StoreOrder) => unknown]> = [
  ['Order ID', o => o.order_number], ['Created at', o => o.created_at], ['Customer', o => o.customer_name],
  ['Mobile', o => o.mobile], ['Player ID', o => o.player_id], ['Package', o => o.product_name],
  ['Quantity', o => o.quantity], ['Unit price (BDT)', o => o.unit_price], ['Total (BDT)', o => o.total_amount],
  ['Status', o => o.status], ['Payment method', o => paymentOf(o)?.method ?? ''],
  ['Sender mobile', o => paymentOf(o)?.sender_mobile ?? ''], ['Transaction ID', o => paymentOf(o)?.transaction_id ?? ''],
  ['Payment status', o => paymentOf(o)?.status ?? ''],
];

export function csvCell(value: unknown): string {
  let text = value == null ? '' : String(value);
  // Prevent spreadsheet formula execution for untrusted values.
  if (/^[\s]*[=+\-@]/.test(text)) text = `'${text}`;
  return `"${text.replaceAll('"', '""')}"`;
}

export function serializeOrdersCsv(orders: StoreOrder[]): string {
  const lines = [columns.map(([label]) => csvCell(label)).join(',')];
  for (const order of orders) lines.push(columns.map(([, value]) => csvCell(value(order))).join(','));
  return `\uFEFF${lines.join('\r\n')}`;
}

export function downloadOrdersCsv(orders: StoreOrder[], filename = 'diamond-hub-orders.csv'): void {
  if (typeof document === 'undefined' || typeof URL === 'undefined' || !URL.createObjectURL) throw new Error('CSV download is unavailable in this browser.');
  const blob = new Blob([serializeOrdersCsv(orders)], { type: 'text/csv;charset=utf-8;' });
  const url = URL.createObjectURL(blob);
  const link = document.createElement('a');
  link.href = url;
  link.download = filename;
  link.style.display = 'none';
  document.body.appendChild(link);
  try {
    link.click();
  } finally {
    link.remove();
    window.setTimeout(() => URL.revokeObjectURL(url), 1000);
  }
}
