-- Diamond Hub BD initial schema. Run once in Supabase SQL Editor for the supplied project.
-- Never place the service_role key in frontend code.
create extension if not exists pgcrypto;

create table if not exists public.dhbd_profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  mobile text not null default '',
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.dhbd_handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.dhbd_profiles (id, full_name, mobile)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''), coalesce(new.raw_user_meta_data->>'mobile',''))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists dhbd_on_auth_user_created on auth.users;
create trigger dhbd_on_auth_user_created after insert on auth.users
for each row execute procedure public.dhbd_handle_new_user();

create or replace function public.dhbd_is_admin()
returns boolean language sql stable security definer set search_path = public, auth
as $$
  select exists (select 1 from public.dhbd_profiles where id = auth.uid() and role = 'admin');
$$;
revoke all on function public.dhbd_is_admin() from public;
grant execute on function public.dhbd_is_admin() to anon, authenticated;

create table if not exists public.products (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,
  category text not null check (category in ('diamonds','weekly','monthly')),
  diamonds integer,
  benefits text[] not null default '{}',
  price numeric(10,2) not null check (price > 0),
  original_price numeric(10,2),
  badge text,
  delivery_time text not null default 'Usually within 10–30 minutes',
  is_available boolean not null default true,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Cost and profit fields intentionally live in a separate admin-only table.
create table if not exists public.product_pricing (
  product_id uuid primary key references public.products(id) on delete cascade,
  base_cost numeric(10,2) not null default 0 check (base_cost >= 0),
  fixed_profit numeric(10,2) not null default 0 check (fixed_profit >= 0),
  margin_percent numeric(7,2) not null default 0 check (margin_percent >= 0),
  pricing_mode text not null default 'manual' check (pricing_mode in ('manual','fixed_profit','percentage')),
  min_margin numeric(10,2) not null default 0 check (min_margin >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  order_number text not null unique,
  user_id uuid not null references auth.users(id) on delete restrict,
  product_id uuid references public.products(id) on delete set null,
  product_name text not null,
  product_category text not null,
  player_id text not null,
  in_game_name text,
  customer_name text not null,
  mobile text not null,
  email text,
  quantity integer not null check (quantity between 1 and 10),
  unit_price numeric(10,2) not null check (unit_price > 0),
  total_amount numeric(10,2) not null check (total_amount > 0),
  special_note text,
  status text not null default 'under_review' check (status in ('pending_payment','payment_submitted','under_review','payment_verified','processing','completed','rejected','cancelled','refunded')),
  customer_note text,
  internal_note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists orders_user_created_idx on public.orders(user_id, created_at desc);
create index if not exists orders_status_created_idx on public.orders(status, created_at desc);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  order_id uuid not null unique references public.orders(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  method text not null check (method in ('bkash','nagad')),
  payment_number text not null default '01616859151',
  sender_mobile text not null,
  transaction_id text not null unique,
  amount numeric(10,2) not null check (amount > 0),
  screenshot_path text,
  status text not null default 'under_review' check (status in ('under_review','verified','rejected','refunded')),
  rejection_reason text,
  created_at timestamptz not null default now(),
  verified_at timestamptz
);

create table if not exists public.faqs (
  id uuid primary key default gen_random_uuid(),
  question text not null,
  answer text not null,
  is_active boolean not null default true,
  sort_order integer not null default 0
);
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  display_name text not null,
  body text not null,
  rating integer not null default 5 check (rating between 1 and 5),
  is_approved boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.support_tickets (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_id uuid references public.orders(id) on delete set null,
  subject text not null,
  message text not null,
  status text not null default 'open' check (status in ('open','in_progress','resolved','closed')),
  created_at timestamptz not null default now()
);
create table if not exists public.site_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  is_public boolean not null default false,
  updated_at timestamptz not null default now()
);
create table if not exists public.admin_activity_logs (
  id uuid primary key default gen_random_uuid(),
  admin_id uuid not null references auth.users(id) on delete restrict,
  action text not null,
  entity_type text not null,
  entity_id uuid,
  details jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

insert into public.products (slug,name,category,diamonds,price,original_price,badge,sort_order) values
('diamonds-25','25 Diamonds','diamonds',25,35,null,null,1),
('diamonds-50','50 Diamonds','diamonds',50,65,null,null,2),
('diamonds-100','100 Diamonds','diamonds',100,120,null,'Popular',3),
('diamonds-115','115 Diamonds','diamonds',115,135,null,null,4),
('diamonds-240','240 Diamonds','diamonds',240,265,null,'Best value',5),
('diamonds-355','355 Diamonds','diamonds',355,390,null,null,6),
('diamonds-480','480 Diamonds','diamonds',480,520,null,null,7),
('diamonds-610','610 Diamonds','diamonds',610,650,null,'Recommended',8),
('diamonds-850','850 Diamonds','diamonds',850,890,null,null,9),
('diamonds-1090','1090 Diamonds','diamonds',1090,1120,null,null,10),
('diamonds-1360','1360 Diamonds','diamonds',1360,1390,null,'Premium',11),
('diamonds-2180','2180 Diamonds','diamonds',2180,2150,null,null,12),
('diamonds-5600','5600 Diamonds','diamonds',5600,5350,null,null,13),
('weekly','Weekly Membership','weekly',null,155,null,null,20),
('weekly-plus','Weekly Membership Plus','weekly',null,295,null,'Popular',21),
('double-weekly','Double Weekly Membership','weekly',null,305,null,null,22),
('premium-weekly','Premium Weekly Bundle','weekly',null,445,null,'Best value',23),
('monthly','Monthly Membership','monthly',null,720,null,null,30),
('monthly-plus','Monthly Membership Plus','monthly',null,1050,null,'Popular',31),
('premium-monthly','Premium Monthly Bundle','monthly',null,1400,null,'Premium',32)
on conflict (slug) do nothing;
insert into public.product_pricing (product_id,base_cost) select id, price from public.products on conflict (product_id) do nothing;

insert into public.faqs (question,answer,sort_order) values
('How long does delivery take?','Most top-ups are completed within 10–30 minutes after a real person verifies your bKash or Nagad transaction. Busy periods can take longer.',1),
('What payment methods can I use?','We currently accept bKash and Nagad Send Money only. Send the exact order total to 01616859151 and submit the transaction ID.',2),
('Why is my order under review?','Every payment is checked manually. Your order stays under review until an admin confirms the amount, sender and transaction ID.',3),
('What details do I need?','Enter your Free Fire Player ID carefully, then your name, mobile number and valid payment transaction details.',4),
('Can I request a refund?','Refund requests are handled according to the store’s verification and delivery policy. A refund is not automatic.',5)
on conflict do nothing;
insert into public.site_settings (key,value,is_public) values
('payment', '{"methods":["bkash","nagad"],"number":"01616859151","type":"manual"}'::jsonb, true),
('store', '{"name":"Diamond Hub BD","currency":"BDT","independent_store":true}'::jsonb, true)
on conflict (key) do nothing;

create sequence if not exists public.order_number_seq;
select setval('public.order_number_seq', coalesce(max(split_part(order_number,'-',3)::bigint),1), count(*)>0)
from public.orders where order_number like 'DHBD-%' and split_part(order_number,'-',3) ~ '^[0-9]+$';
create or replace function public.dhbd_submit_order(
  p_product_id uuid,
  p_quantity integer,
  p_full_name text,
  p_mobile text,
  p_player_id text,
  p_method text,
  p_sender_mobile text,
  p_transaction_id text,
  p_paid_amount numeric,
  p_in_game_name text default null,
  p_email text default null,
  p_special_note text default null
)
returns table (order_id uuid, order_number text, total_amount numeric)
language plpgsql security definer set search_path = public, auth
as $$
declare
  v_product public.products%rowtype;
  v_order_id uuid;
  v_order_number text;
  v_total numeric(10,2);
begin
  if auth.uid() is null then raise exception 'Sign in to place an order'; end if;
  if p_quantity < 1 or p_quantity > 10 then raise exception 'Quantity must be between 1 and 10'; end if;
  if coalesce(length(trim(p_full_name)),0) < 2 then raise exception 'Enter your full name'; end if;
  if coalesce(length(trim(p_mobile)),0) < 8 then raise exception 'Enter a valid mobile number'; end if;
  if coalesce(length(trim(p_player_id)),0) < 5 then raise exception 'Enter a valid Free Fire Player ID'; end if;
  if p_method not in ('bkash','nagad') then raise exception 'Select bKash or Nagad'; end if;
  if coalesce(length(trim(p_sender_mobile)),0) < 8 then raise exception 'Enter the payment sender number'; end if;
  if coalesce(length(trim(p_transaction_id)),0) < 6 or length(trim(p_transaction_id)) > 80 then raise exception 'Enter a valid transaction ID'; end if;
  perform pg_advisory_xact_lock(hashtextextended(lower(trim(p_transaction_id)),0));
  if exists (select 1 from public.payments where lower(transaction_id)=lower(trim(p_transaction_id))) then raise exception 'This transaction ID has already been submitted'; end if;
  select * into v_product from public.products where id = p_product_id and is_active = true and is_available = true for share;
  if not found then raise exception 'This package is unavailable'; end if;
  v_total := v_product.price * p_quantity;
  if p_paid_amount is null or p_paid_amount <> v_total then raise exception 'Payment amount must match the exact order total'; end if;
  v_order_number := 'DHBD-' || to_char(now(), 'YYYY') || '-' || lpad(nextval('public.order_number_seq')::text,6,'0');
  insert into public.orders (order_number,user_id,product_id,product_name,product_category,player_id,in_game_name,customer_name,mobile,email,quantity,unit_price,total_amount,special_note,status)
  values (v_order_number,auth.uid(),v_product.id,v_product.name,v_product.category,trim(p_player_id),nullif(trim(p_in_game_name),''),trim(p_full_name),trim(p_mobile),nullif(trim(p_email),''),p_quantity,v_product.price,v_total,nullif(trim(p_special_note),''),'under_review')
  returning id into v_order_id;
  insert into public.payments (order_id,user_id,method,sender_mobile,transaction_id,amount,status)
  values (v_order_id,auth.uid(),p_method,trim(p_sender_mobile),trim(p_transaction_id),v_total,'under_review');
  return query select v_order_id,v_order_number,v_total;
end;
$$;
revoke all on function public.dhbd_submit_order(uuid,integer,text,text,text,text,text,text,numeric,text,text,text) from public;
grant execute on function public.dhbd_submit_order(uuid,integer,text,text,text,text,text,text,numeric,text,text,text) to authenticated;

create or replace function public.set_updated_at()
returns trigger language plpgsql set search_path = public
as $$ begin new.updated_at = now(); return new; end; $$;
drop trigger if exists products_updated_at on public.products;
create trigger products_updated_at before update on public.products for each row execute procedure public.set_updated_at();
drop trigger if exists profiles_updated_at on public.dhbd_profiles;
create trigger profiles_updated_at before update on public.dhbd_profiles for each row execute procedure public.set_updated_at();
drop trigger if exists orders_updated_at on public.orders;
create trigger orders_updated_at before update on public.orders for each row execute procedure public.set_updated_at();

-- RLS: public catalog/content reads only; all financial/identity/order records remain scoped.
do $$ declare t text; begin
  foreach t in array array['dhbd_profiles','products','product_pricing','orders','payments','faqs','reviews','support_tickets','site_settings','admin_activity_logs'] loop
    execute format('alter table public.%I enable row level security', t);
  end loop;
end $$;

-- Remove pre-existing permissive policies on the three legacy commerce tables before applying
-- the owner/admin policies below. This preserves data while closing old anonymous access paths.
do $$ declare p record; begin
  for p in select schemaname, tablename, policyname from pg_policies
    where schemaname='public' and tablename in ('products','orders','payments')
  loop execute format('drop policy %I on %I.%I',p.policyname,p.schemaname,p.tablename); end loop;
end $$;

drop policy if exists "profile owner or admin read" on public.dhbd_profiles;
create policy "profile owner or admin read" on public.dhbd_profiles for select to authenticated using (id = auth.uid() or public.dhbd_is_admin());
drop policy if exists "profile owner update" on public.dhbd_profiles;
create policy "profile owner update" on public.dhbd_profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());
drop policy if exists "products public read active" on public.products;
create policy "products public read active" on public.products for select using (is_active = true or public.dhbd_is_admin());
drop policy if exists "products admin manage" on public.products;
create policy "products admin manage" on public.products for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "pricing admin only" on public.product_pricing;
create policy "pricing admin only" on public.product_pricing for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "orders owner or admin read" on public.orders;
create policy "orders owner or admin read" on public.orders for select to authenticated using (user_id = auth.uid() or public.dhbd_is_admin());
drop policy if exists "orders admin update" on public.orders;
create policy "orders admin update" on public.orders for update to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "payments owner or admin read" on public.payments;
create policy "payments owner or admin read" on public.payments for select to authenticated using (user_id = auth.uid() or public.dhbd_is_admin());
drop policy if exists "payments admin update" on public.payments;
create policy "payments admin update" on public.payments for update to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "faqs public read active" on public.faqs;
create policy "faqs public read active" on public.faqs for select using (is_active = true or public.dhbd_is_admin());
drop policy if exists "faqs admin manage" on public.faqs;
create policy "faqs admin manage" on public.faqs for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "reviews approved public" on public.reviews;
create policy "reviews approved public" on public.reviews for select using (is_approved = true or public.dhbd_is_admin());
drop policy if exists "reviews admin manage" on public.reviews;
create policy "reviews admin manage" on public.reviews for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "ticket owner or admin read" on public.support_tickets;
create policy "ticket owner or admin read" on public.support_tickets for select to authenticated using (user_id = auth.uid() or public.dhbd_is_admin());
drop policy if exists "ticket owner create" on public.support_tickets;
create policy "ticket owner create" on public.support_tickets for insert to authenticated with check (user_id = auth.uid());
drop policy if exists "ticket admin update" on public.support_tickets;
create policy "ticket admin update" on public.support_tickets for update to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "settings public or admin read" on public.site_settings;
create policy "settings public or admin read" on public.site_settings for select using (is_public = true or public.dhbd_is_admin());
drop policy if exists "settings admin manage" on public.site_settings;
create policy "settings admin manage" on public.site_settings for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
drop policy if exists "activity admin only" on public.admin_activity_logs;
create policy "activity admin only" on public.admin_activity_logs for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());

-- PostgREST needs relation-level SELECT for the catalog REST endpoint. Fail closed
-- if a legacy products table has private pricing/supplier fields.
do $$ begin
  if exists (
    select 1 from pg_attribute
    where attrelid='public.products'::regclass and attnum>0 and not attisdropped
      and attname ~* '(cost|profit|margin|wholesale|supplier|purchase)'
  ) then
    raise exception 'Refusing public product SELECT while cost/profit columns exist on public.products';
  end if;
end $$;
revoke all privileges on table public.products, public.orders, public.payments from public, anon, authenticated;
grant select on table public.products to anon, authenticated;
grant select on public.faqs, public.reviews, public.site_settings to anon, authenticated;
revoke all privileges on table public.dhbd_profiles from public, anon, authenticated;
revoke update (role) on table public.dhbd_profiles from public, anon, authenticated;
grant select on public.dhbd_profiles to authenticated;
grant update (full_name,mobile) on public.dhbd_profiles to authenticated;
grant select, insert on public.support_tickets to authenticated;
grant insert on public.admin_activity_logs to authenticated;
grant all on public.product_pricing, public.faqs, public.reviews, public.site_settings to authenticated;
grant all on public.product_pricing, public.admin_activity_logs to authenticated;

-- Private screenshot storage; only the owning account can upload to the order-id folder.
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('payment-proofs','payment-proofs',false,5242880,array['image/jpeg','image/png','image/webp'])
on conflict (id) do update set public=false, file_size_limit=5242880, allowed_mime_types=array['image/jpeg','image/png','image/webp'];

-- Storage policies must not require direct SELECT on orders/payments.
create or replace function public.dhbd_can_upload_payment_proof(p_path text)
returns boolean language plpgsql stable security definer set search_path = ''
as $$
declare v_order_id uuid;
begin
  if auth.uid() is null or p_path is null then return false; end if;
  begin v_order_id := split_part(p_path,'/',1)::uuid;
  exception when invalid_text_representation then return false; end;
  return exists (select 1 from public.orders o where o.id=v_order_id and o.user_id=auth.uid() and o.status='under_review');
end;
$$;
create or replace function public.dhbd_can_read_payment_proof(p_path text)
returns boolean language plpgsql stable security definer set search_path = ''
as $$
declare v_order_id uuid;
begin
  if auth.uid() is null or p_path is null then return false; end if;
  begin v_order_id := split_part(p_path,'/',1)::uuid;
  exception when invalid_text_representation then return false; end;
  return public.dhbd_is_admin() or exists (select 1 from public.orders o where o.id=v_order_id and o.user_id=auth.uid());
end;
$$;
revoke all on function public.dhbd_can_upload_payment_proof(text) from public, anon, authenticated;
revoke all on function public.dhbd_can_read_payment_proof(text) from public, anon, authenticated;
grant execute on function public.dhbd_can_upload_payment_proof(text) to authenticated;
grant execute on function public.dhbd_can_read_payment_proof(text) to authenticated;

drop policy if exists "order owner upload payment proof" on storage.objects;
create policy "order owner upload payment proof" on storage.objects for insert to authenticated with check (bucket_id = 'payment-proofs' and public.dhbd_can_upload_payment_proof(name));
drop policy if exists "owner or admin read payment proof" on storage.objects;
create policy "owner or admin read payment proof" on storage.objects for select to authenticated using (bucket_id = 'payment-proofs' and public.dhbd_can_read_payment_proof(name));


-- Customer can attach only an uploaded private object beneath their own order UUID.
create or replace function public.dhbd_attach_payment_proof(p_order_id uuid, p_path text)
returns void language plpgsql security definer set search_path = public, auth, storage
as $$
begin
  if auth.uid() is null then raise exception 'Sign in to attach a payment screenshot'; end if;
  if p_path is null or split_part(p_path,'/',1) <> p_order_id::text then raise exception 'Invalid payment proof path'; end if;
  if not exists (select 1 from storage.objects where bucket_id='payment-proofs' and name=p_path) then raise exception 'Payment screenshot was not found'; end if;
  if not exists (select 1 from public.orders where id=p_order_id and user_id=auth.uid() and status='under_review') then raise exception 'Order not found or no longer accepts payment proof'; end if;
  update public.payments set screenshot_path=p_path where order_id=p_order_id and user_id=auth.uid() and status='under_review';
  if not found then raise exception 'Payment record not found'; end if;
end;
$$;
revoke all on function public.dhbd_attach_payment_proof(uuid,text) from public;
grant execute on function public.dhbd_attach_payment_proof(uuid,text) to authenticated;

-- Optional cost-plus pricing: admin-controlled settings update products.price automatically.
create or replace function public.dhbd_apply_product_pricing()
returns trigger language plpgsql security definer set search_path = public
as $$
declare v_price numeric(10,2);
begin
  if new.pricing_mode = 'fixed_profit' then
    v_price := new.base_cost + new.fixed_profit;
  elsif new.pricing_mode = 'percentage' then
    v_price := new.base_cost + new.fixed_profit + (new.base_cost * new.margin_percent / 100);
  else
    return new;
  end if;
  if v_price < new.base_cost + new.min_margin then
    raise exception 'Calculated price is below the configured minimum margin';
  end if;
  update public.products set price = v_price where id = new.product_id;
  return new;
end;
$$;
drop trigger if exists product_pricing_apply on public.product_pricing;
create trigger product_pricing_apply before insert or update of base_cost,fixed_profit,margin_percent,pricing_mode,min_margin on public.product_pricing
for each row execute procedure public.dhbd_apply_product_pricing();
