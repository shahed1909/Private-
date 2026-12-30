-- Diamond Hub BD feature upgrades. Run after the existing migrations.
-- All new customer/admin data is protected by RLS; no service-role key belongs in the browser.

create table if not exists public.wishlists (
  user_id uuid not null references auth.users(id) on delete cascade,
  product_id uuid not null references public.products(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, product_id)
);

alter table public.reviews add column if not exists user_id uuid references auth.users(id) on delete set null;
alter table public.reviews add column if not exists product_id uuid references public.products(id) on delete set null;
alter table public.reviews add column if not exists title text not null default '';
alter table public.reviews add column if not exists updated_at timestamptz not null default now();

create table if not exists public.coupons (
  id uuid primary key default gen_random_uuid(),
  code text not null unique,
  discount_type text not null check (discount_type in ('fixed','percent')),
  discount_value numeric(10,2) not null check (discount_value > 0),
  min_order_amount numeric(10,2) not null default 0 check (min_order_amount >= 0),
  usage_limit integer check (usage_limit is null or usage_limit > 0),
  used_count integer not null default 0 check (used_count >= 0),
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  check (expires_at is null or expires_at > starts_at)
);

create table if not exists public.reward_points (
  user_id uuid primary key references auth.users(id) on delete cascade,
  balance integer not null default 0 check (balance >= 0),
  lifetime_earned integer not null default 0 check (lifetime_earned >= 0),
  updated_at timestamptz not null default now()
);

create table if not exists public.referrals (
  id uuid primary key default gen_random_uuid(),
  referrer_id uuid not null references auth.users(id) on delete cascade,
  referred_id uuid not null unique references auth.users(id) on delete cascade,
  code text not null,
  status text not null default 'pending' check (status in ('pending','qualified','rewarded')),
  reward_points integer not null default 0 check (reward_points >= 0),
  created_at timestamptz not null default now()
);

create table if not exists public.promo_banners (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  body text not null default '',
  cta_label text,
  cta_url text,
  image_url text,
  starts_at timestamptz not null default now(),
  expires_at timestamptz,
  is_active boolean not null default true,
  sort_order integer not null default 0,
  created_at timestamptz not null default now()
);

create table if not exists public.notifications (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  kind text not null default 'system',
  title text not null,
  body text not null default '',
  order_id uuid references public.orders(id) on delete cascade,
  is_read boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists notifications_user_created_idx on public.notifications(user_id, created_at desc);

alter table public.wishlists enable row level security;
alter table public.coupons enable row level security;
alter table public.reward_points enable row level security;
alter table public.referrals enable row level security;
alter table public.promo_banners enable row level security;
alter table public.notifications enable row level security;

do $$ declare p record; begin
  for p in select * from (values
    ('wishlists','wishlist owner manage'),('reviews','reviews public approved'),('reviews','reviews owner create'),
    ('coupons','coupons admin manage'),('reward_points','rewards owner or admin'),('reward_points','rewards admin manage'),
    ('referrals','referrals owner or admin'),('referrals','referrals owner create'),('referrals','referrals admin manage'),
    ('promo_banners','banners public active'),('promo_banners','banners admin manage'),
    ('notifications','notifications owner or admin'),('notifications','notifications owner update')
  ) as x(tablename, policyname) loop
    execute format('drop policy if exists %I on public.%I', p.policyname, p.tablename);
  end loop;
end $$;
create policy "wishlist owner manage" on public.wishlists for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "reviews public approved" on public.reviews for select using (is_approved = true or public.dhbd_is_admin());
create policy "reviews owner create" on public.reviews for insert to authenticated with check (user_id = auth.uid());
create policy "coupons admin manage" on public.coupons for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
create policy "rewards owner or admin" on public.reward_points for select to authenticated using (user_id = auth.uid() or public.dhbd_is_admin());
create policy "rewards admin manage" on public.reward_points for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
create policy "referrals owner or admin" on public.referrals for select to authenticated using (referrer_id = auth.uid() or referred_id = auth.uid() or public.dhbd_is_admin());
create policy "referrals owner create" on public.referrals for insert to authenticated with check (referrer_id = auth.uid() or referred_id = auth.uid());
create policy "referrals admin manage" on public.referrals for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
create policy "banners public active" on public.promo_banners for select using ((is_active and now() >= starts_at and (expires_at is null or now() < expires_at)) or public.dhbd_is_admin());
create policy "banners admin manage" on public.promo_banners for all to authenticated using (public.dhbd_is_admin()) with check (public.dhbd_is_admin());
create policy "notifications owner or admin" on public.notifications for select to authenticated using (user_id = auth.uid() or public.dhbd_is_admin());
create policy "notifications owner update" on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

revoke all on public.wishlists, public.coupons, public.reward_points, public.referrals, public.promo_banners, public.notifications from anon;
grant select, insert, update, delete on public.wishlists to authenticated;
grant select, insert on public.reviews to authenticated;
grant select on public.reviews, public.promo_banners to anon, authenticated;
grant all on public.coupons, public.reward_points, public.referrals, public.promo_banners to authenticated;
grant select, update on public.notifications to authenticated;

grant select, insert, update on public.reviews to authenticated;

create or replace function public.dhbd_notify_admins_new_order()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.notifications (user_id, kind, title, body, order_id)
  select p.id, 'new_order', 'New order received',
         'Order ' || new.order_number || ' needs payment review for ' || new.product_name || '.', new.id
  from public.dhbd_profiles p where p.role = 'admin';
  return new;
end;
$$;
drop trigger if exists dhbd_order_admin_notification on public.orders;
create trigger dhbd_order_admin_notification after insert on public.orders
for each row execute procedure public.dhbd_notify_admins_new_order();

create or replace function public.dhbd_mark_notification_read(p_id uuid)
returns void language sql security definer set search_path = public, auth
as $$ update public.notifications set is_read = true where id = p_id and user_id = auth.uid(); $$;
revoke all on function public.dhbd_mark_notification_read(uuid) from public;
grant execute on function public.dhbd_mark_notification_read(uuid) to authenticated;

create or replace function public.dhbd_update_my_profile(p_full_name text, p_mobile text)
returns void language plpgsql security definer set search_path = public, auth
as $$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if length(trim(coalesce(p_full_name,''))) < 2 then raise exception 'Enter your full name'; end if;
  if length(trim(coalesce(p_mobile,''))) < 8 then raise exception 'Enter a valid mobile number'; end if;
  update public.dhbd_profiles set full_name=trim(p_full_name), mobile=trim(p_mobile) where id=auth.uid();
end;
$$;
revoke all on function public.dhbd_update_my_profile(text,text) from public;
grant execute on function public.dhbd_update_my_profile(text,text) to authenticated;

create or replace function public.dhbd_admin_activity(p_limit integer default 50)
returns setof public.admin_activity_logs language sql security definer set search_path = public, auth
as $$ select * from public.admin_activity_logs where public.dhbd_is_admin() order by created_at desc limit greatest(1, least(p_limit, 200)); $$;
revoke all on function public.dhbd_admin_activity(integer) from public;
grant execute on function public.dhbd_admin_activity(integer) to authenticated;

insert into public.site_settings (key,value,is_public)
values ('notifications','{"admin_new_order":true,"customer_status_updates":true}'::jsonb,false)
on conflict (key) do nothing;
