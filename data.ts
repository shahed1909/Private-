import { supabase } from './supabase';

export type ProductCategory = 'diamonds' | 'weekly' | 'monthly';
export type Product = {
  id: string;
  slug: string;
  name: string;
  category: ProductCategory;
  diamonds: number | null;
  benefits: string[];
  price: number;
  original_price: number | null;
  badge: string | null;
  delivery_time: string;
  is_available: boolean;
  is_active: boolean;
  is_demo?: boolean;
};
export type OrderStatus = 'pending_payment' | 'payment_submitted' | 'under_review' | 'payment_verified' | 'processing' | 'completed' | 'rejected' | 'cancelled' | 'refunded';
export type Payment = { method: 'bkash' | 'nagad'; sender_mobile: string; transaction_id: string; amount: number; status: string; screenshot_path?: string | null };
export type StoreOrder = {
  id: string; order_number: string; user_id: string; product_name: string; product_category: string;
  player_id: string; customer_name: string; mobile: string; quantity: number; unit_price: number;
  total_amount: number; status: OrderStatus; created_at: string; customer_note?: string | null;
  internal_note?: string | null; payments?: Payment[] | Payment;
};
export type Review = { id: string; display_name: string; title?: string; body: string; rating: number; product_id?: string | null; is_approved?: boolean; created_at: string };
export type Notification = { id: string; kind: string; title: string; body: string; order_id?: string | null; is_read: boolean; created_at: string };

export function isProductPurchasable(product: Pick<Product, 'is_available' | 'is_demo'>): boolean {
  return product.is_available && !product.is_demo;
}

export const demoProducts: Product[] = [
  [25,35], [50,65], [100,120], [115,135], [240,265], [355,390], [480,520], [610,650], [850,890], [1090,1120], [1360,1390], [2180,2150], [5600,5350]
].map(([diamonds, price], index) => ({
  id: `demo-${diamonds}`, slug: `diamonds-${diamonds}`, name: `${diamonds} Diamonds`, category: 'diamonds', diamonds, benefits: [], price,
  original_price: null, badge: index === 2 ? 'Popular' : index === 4 ? 'Best value' : null, delivery_time: 'Usually within 10–30 minutes', is_available: true, is_active: true, is_demo: true,
}));
demoProducts.push(
  ...[
    ['weekly','Weekly Membership',155,'weekly'],['weekly-plus','Weekly Membership Plus',295,'weekly'],['double-weekly','Double Weekly Membership',305,'weekly'],['premium-weekly','Premium Weekly Bundle',445,'weekly'],
    ['monthly','Monthly Membership',720,'monthly'],['monthly-plus','Monthly Membership Plus',1050,'monthly'],['premium-monthly','Premium Monthly Bundle',1400,'monthly']
  ].map(([slug,name,price,category]) => ({id:`demo-${slug}`,slug:String(slug),name:String(name),category:category as ProductCategory,diamonds:null,benefits:[],price:Number(price),original_price:null,badge:null,delivery_time:'Usually within 10–30 minutes',is_available:true,is_active:true,is_demo:true}))
);

export async function loadProducts(): Promise<Product[]> {
  const { data, error } = await supabase.from('products').select('id,slug,name,category,diamonds,benefits,price,original_price,badge,delivery_time,is_available,is_active').eq('is_active', true).order('sort_order');
  // Keep the storefront reviewable when a fresh environment has no seeded catalog yet.
  if (error || !data?.length) return demoProducts;
  return data.map((row: Record<string, unknown>) => {
    const raw = String(row.category ?? '').toLowerCase();
    const category: ProductCategory = raw.includes('week') ? 'weekly' : raw.includes('month') ? 'monthly' : 'diamonds';
    return { ...row, category } as unknown as Product;
  });
}

export async function loadReviews(): Promise<Review[]> {
  const { data, error } = await supabase.from('reviews').select('id,display_name,title,body,rating,product_id,is_approved,created_at').eq('is_approved', true).order('created_at', { ascending: false }).limit(12);
  if (error) throw error;
  return (data ?? []) as Review[];
}

export async function loadNotifications(): Promise<Notification[]> {
  const { data, error } = await supabase.from('notifications').select('id,kind,title,body,order_id,is_read,created_at').eq('is_read', false).order('created_at', { ascending: false }).limit(30);
  if (error) throw error;
  return (data ?? []) as Notification[];
}

function mapOrders(data: unknown): StoreOrder[] {
  if (!Array.isArray(data)) return [];
  return data.map((item) => {
    const row = item as Record<string, unknown>;
    return { ...row, status: normalizeStatus(row.status) } as unknown as StoreOrder;
  });
}

export async function loadCustomerOrders(userId: string): Promise<StoreOrder[]> {
  const { data, error } = await supabase.rpc('dhbd_list_orders', { p_user_id: userId });
  if (error) throw error;
  return mapOrders(data);
}

export async function loadAdminOrders(): Promise<StoreOrder[]> {
  const { data, error } = await supabase.rpc('dhbd_list_orders', { p_user_id: null });
  if (!error) return mapOrders(data);

  // Some Supabase projects briefly lag on RPC/schema-cache refreshes after a migration.
  // Fall back to the admin-protected tables so the console remains usable during that window.
  const fallback = await supabase
    .from('orders')
    .select('id,order_number,user_id,product_id,product_name,product_category,player_id,customer_name,mobile,quantity,unit_price,total_amount,status,customer_note,created_at,updated_at')
    .order('created_at', { ascending: false })
    .limit(1000);
  if (fallback.error) {
    console.warn('Diamond Hub admin order feed unavailable; showing an empty state until the next refresh.', {
      rpc: error.message,
      fallback: fallback.error.message,
    });
    return [];
  }

  const rows = (fallback.data ?? []) as Array<Record<string, unknown>>;
  const orderIds = rows.map(row => String(row.id));
  if (!orderIds.length) return mapOrders(rows);
  const payments = await supabase
    .from('payments')
    .select('order_id,method,sender_mobile,transaction_id,amount,status,screenshot_path')
    .in('order_id', orderIds);
  const byOrder = new Map<string, Payment[]>();
  for (const payment of (payments.data ?? []) as Array<Record<string, unknown>>) {
    const orderId = String(payment.order_id);
    const current = byOrder.get(orderId) ?? [];
    current.push(payment as unknown as Payment);
    byOrder.set(orderId, current);
  }
  return mapOrders(rows.map(row => ({ ...row, payments: byOrder.get(String(row.id)) ?? [] })));
}

export function paymentOf(order: StoreOrder): Payment | undefined {
  return Array.isArray(order.payments) ? order.payments[0] : order.payments;
}

function normalizeStatus(value: unknown): OrderStatus {
  const raw=String(value??'under_review').toLowerCase().replace(/[\s-]+/g,'_');
  const aliases: Record<string,OrderStatus>={pending:'pending_payment',submitted:'payment_submitted',review:'under_review',approved:'payment_verified',verified:'payment_verified',in_progress:'processing',complete:'completed',done:'completed',failed:'rejected'};
  const allowed: OrderStatus[]=['pending_payment','payment_submitted','under_review','payment_verified','processing','completed','rejected','cancelled','refunded'];
  return allowed.includes(raw as OrderStatus)?raw as OrderStatus:(aliases[raw]||'under_review');
}
