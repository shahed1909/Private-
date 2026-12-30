import { describe, expect, it } from 'vitest';
import { csvCell, serializeOrdersCsv } from './csv';
import type { StoreOrder } from './data';

const sample: StoreOrder = {
  id: '1', order_number: 'DHBD-2026-000001', user_id: 'u1', product_name: 'Weekly, "Plus"', product_category: 'weekly',
  player_id: '=IMPORTXML("x")', customer_name: 'Mina, Rahman', mobile: '01700000000', quantity: 1, unit_price: 295,
  total_amount: 295, status: 'under_review', created_at: '2026-12-27T12:00:00Z',
  payments: [{ method: 'bkash', sender_mobile: '01800000000', transaction_id: 'TXN-1', amount: 295, status: 'under_review' }],
};

describe('orders CSV export', () => {
  it('quotes commas and doubles embedded quotes, while preserving Unicode BOM', () => {
    const csv = serializeOrdersCsv([sample]);
    expect(csv.startsWith('\uFEFF')).toBe(true);
    expect(csv).toContain('"Weekly, ""Plus"""');
    expect(csv).toContain('"Mina, Rahman"');
    expect(csv).toContain('\r\n');
  });
  it('neutralizes spreadsheet formulas in untrusted fields', () => {
    expect(csvCell('=SUM(A1:A3)')).toBe('"\'=SUM(A1:A3)"');
  });
  it('produces a valid header-only file for no orders', () => {
    const csv = serializeOrdersCsv([]);
    expect(csv.split('\r\n')).toHaveLength(1);
    expect(csv).toContain('"Order ID"');
  });
});
