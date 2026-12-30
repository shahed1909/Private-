import { describe, expect, it } from 'vitest';
import { errorMessage } from './errors';

describe('errorMessage', () => {
  it('reads native Error messages', () => {
    expect(errorMessage(new Error('Payment failed'))).toBe('Payment failed');
  });

  it('reads Supabase-style structured errors', () => {
    expect(errorMessage({ message: 'Payment amount must match the exact order total', code: 'P0001' })).toBe('Payment amount must match the exact order total');
  });

  it('includes useful details and hints when supplied', () => {
    expect(errorMessage({ message: 'RPC failed', details: 'Function not found', hint: 'Run the migration' })).toBe('RPC failed — Function not found — Run the migration');
  });

  it('uses a fallback for empty unknown values', () => {
    expect(errorMessage(null, 'Checkout failed')).toBe('Checkout failed');
  });
});
