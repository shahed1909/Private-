-- Compatibility pass for the existing Diamond Hub Supabase project.
-- Run this BEFORE 202612270001_diamond_hub.sql. It only adds compatible columns/indexes
-- and backfills identifiers; it does not drop tables, delete rows, or rewrite customer history.
create extension if not exists pgcrypto;

-- Existing products table was confirmed to have id, name, category, diamonds, price,
-- original_price, delivery_time, description, sort_order, created_at, updated_at.
create table if not exists public.products (
  id uuid primary key default gen_random_uuid(), name text not null, category text not null default 'diamonds',
  diamonds integer, price numeric(10,2) not null default 0, original_price numeric(10,2),
  delivery_time text not null default 'Usually within 10–30 minutes', description text,
  sort_order integer not null default 0, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
alter table public.products add column if not exists slug text;
alter table public.products add column if not exists benefits text[] not null default '{}';
alter table public.products add column if not exists badge text;
alter table public.products add column if not exists is_available boolean not null default true;
alter table public.products add column if not exists is_active boolean not null default true;

-- Give existing packages stable slugs. Recognized sample package names get canonical seed slugs;
-- duplicates and unrelated products receive a stable id suffix, preserving all product rows.
with normalized as (
  select id, lower(trim(name)) as n,
    row_number() over (partition by lower(trim(name)) order by id) as duplicate_no
  from public.products where slug is null or trim(slug) = ''
), mapped as (
  select id, duplicate_no,
    case n
      when '25 diamonds' then 'diamonds-25' when '50 diamonds' then 'diamonds-50'
      when '100 diamonds' then 'diamonds-100' when '115 diamonds' then 'diamonds-115'
      when '240 diamonds' then 'diamonds-240' when '355 diamonds' then 'diamonds-355'
      when '480 diamonds' then 'diamonds-480' when '610 diamonds' then 'diamonds-610'
      when '850 diamonds' then 'diamonds-850' when '1090 diamonds' then 'diamonds-1090'
      when '1360 diamonds' then 'diamonds-1360' when '2180 diamonds' then 'diamonds-2180'
      when '5600 diamonds' then 'diamonds-5600' when 'weekly membership' then 'weekly'
      when 'weekly membership plus' then 'weekly-plus' when 'double weekly membership' then 'double-weekly'
      when 'premium weekly bundle' then 'premium-weekly' when 'monthly membership' then 'monthly'
      when 'monthly membership plus' then 'monthly-plus' when 'premium monthly bundle' then 'premium-monthly'
      else regexp_replace(trim(both '-' from regexp_replace(n,'[^a-z0-9]+','-','g')),'-+','-','g')
    end as base_slug
  from normalized
)
update public.products p
set slug = case when m.duplicate_no = 1 then m.base_slug else m.base_slug || '-' || left(replace(p.id::text,'-',''),8) end
from mapped m where p.id = m.id;
create unique index if not exists products_slug_unique_idx on public.products(slug);

-- Existing orders table already has id, user_id, product_id, product_name, customer_name,
-- player_id, quantity, total_amount, status, payment_method, created_at, updated_at.
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(), order_number text, user_id uuid,
  product_id uuid references public.products(id) on delete set null, product_name text not null default '',
  product_category text not null default 'diamonds', player_id text not null default '', in_game_name text,
  customer_name text not null default '', mobile text not null default '', email text,
  quantity integer not null default 1, unit_price numeric(10,2) not null default 0,
  total_amount numeric(10,2) not null default 0, special_note text, status text not null default 'under_review',
  customer_note text, internal_note text, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
alter table public.orders add column if not exists order_number text;
alter table public.orders add column if not exists product_category text not null default 'diamonds';
alter table public.orders add column if not exists in_game_name text;
alter table public.orders add column if not exists mobile text not null default '';
alter table public.orders add column if not exists email text;
alter table public.orders add column if not exists unit_price numeric(10,2) not null default 0;
alter table public.orders add column if not exists special_note text;
alter table public.orders add column if not exists customer_note text;
alter table public.orders add column if not exists internal_note text;
alter table public.orders add column if not exists updated_at timestamptz not null default now();

-- Existing payments table was confirmed to have id, order_id, method, sender_mobile,
-- transaction_id, amount, screenshot_path, created_at.
create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(), order_id uuid not null references public.orders(id) on delete cascade,
  user_id uuid, method text not null default 'bkash', payment_number text not null default '01616859151',
  sender_mobile text not null default '', transaction_id text not null, amount numeric(10,2) not null default 0,
  screenshot_path text, status text not null default 'under_review', rejection_reason text,
  created_at timestamptz not null default now(), verified_at timestamptz
);
alter table public.payments add column if not exists user_id uuid;
alter table public.payments add column if not exists payment_number text not null default '01616859151';
alter table public.payments add column if not exists status text not null default 'under_review';
alter table public.payments add column if not exists rejection_reason text;
alter table public.payments add column if not exists verified_at timestamptz;

-- Fill new order fields from already-associated payment/order data without removing legacy fields.
update public.orders o set mobile = coalesce(nullif(o.mobile,''), p.sender_mobile, '')
from public.payments p where p.order_id = o.id and (o.mobile is null or o.mobile = '');
update public.orders set unit_price = total_amount / greatest(quantity,1) where unit_price = 0 and total_amount > 0;
update public.orders o set product_category = coalesce(nullif(p.category,''),'diamonds')
from public.products p where p.id = o.product_id and (o.product_category is null or o.product_category = 'diamonds');
update public.payments p set user_id = o.user_id from public.orders o where p.order_id = o.id and p.user_id is null and o.user_id is not null;

-- Existing order IDs remain intact. Add readable DHBD identifiers only to rows that lack one.
with ranked as (
  select id, row_number() over (partition by extract(year from created_at) order by created_at,id) as seq,
         extract(year from created_at)::integer as yr
  from public.orders where order_number is null or trim(order_number) = ''
)
update public.orders o set order_number = 'DHBD-' || r.yr::text || '-' || lpad(r.seq::text,6,'0')
from ranked r where o.id = r.id;
create unique index if not exists orders_order_number_unique_idx on public.orders(order_number);
create index if not exists orders_user_created_idx on public.orders(user_id, created_at desc);
create index if not exists orders_status_created_idx on public.orders(status, created_at desc);
create index if not exists payments_order_id_idx on public.payments(order_id);

-- Add a discoverable relationship for PostgREST nesting where the legacy table lacks one.
do $$ begin
  if not exists (select 1 from pg_constraint where conrelid='public.payments'::regclass and confrelid='public.orders'::regclass and contype='f') then
    alter table public.payments add constraint payments_order_compat_fkey foreign key(order_id) references public.orders(id) on delete cascade not valid;
  end if;
end $$;

-- Enforce duplicate transaction protection for new requests. If legacy duplicates exist,
-- the RPC's transaction-scoped lock/check remains authoritative and the migration still succeeds.
do $$ begin
  if not exists (select 1 from public.payments where transaction_id is not null group by lower(transaction_id) having count(*) > 1) then
    create unique index if not exists payments_transaction_id_unique_idx on public.payments(lower(transaction_id)) where transaction_id is not null;
  end if;
end $$;
