import { describe, expect, it } from 'vitest';
import { demoProducts, isProductPurchasable, type Product } from './data';

const liveProduct: Product = {
  ...demoProducts[0],
  id: 'live-product-id',
  is_demo: false,
};

describe('catalog purchase gate', () => {
  it('allows live available products', () => {
    expect(isProductPurchasable(liveProduct)).toBe(true);
  });

  it('blocks fallback preview products', () => {
    expect(isProductPurchasable(demoProducts[0])).toBe(false);
  });

  it('blocks unavailable live products', () => {
    expect(isProductPurchasable({ ...liveProduct, is_available: false })).toBe(false);
  });
});
