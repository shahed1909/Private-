# Diamond Hub BD

A responsive Free Fire top-up storefront for Bangladesh, built with React, TypeScript, Vite and Supabase. It accepts bKash and Nagad manual payment submissions only. Every submitted order begins **Under Review**; this app does not verify payments automatically.

## Feature upgrades

This version includes smart catalog search and price sorting, wishlist controls, approved customer ratings, editable customer profiles, printable digital invoices, live owner new-order alerts, seven-day sales charts, top-selling product summaries, and admin operation modules for customer management, coupons, reviews, promotional banners, rewards, referrals, activity history, and simpler payment review.

## Supabase setup

1. Open the selected Supabase project and go to **SQL Editor**.
2. For a fresh project, run the existing migrations in order, then run `supabase/migrations/202612290000_store_upgrades.sql`. The upgrade migration adds RLS-protected wishlists, review metadata, coupons, reward points, referrals, promotional banners, notifications, profile update RPCs, and the database trigger that alerts every admin when a new order is created.
3. In Supabase **Authentication → URL Configuration**, add the website Preview and final website origin to the allowed redirect URLs. Configure email confirmation as desired for the store.
4. Create your own account through the website's Register page. After registration, replace `admin@example.com` with the exact email used for that account and run this once in SQL Editor:

   ```sql
   update public.dhbd_profiles as p
   set role = 'admin'
   from auth.users as u
   where p.id = u.id
     and lower(u.email) = lower('admin@example.com');
   ```

   The account must already exist so its profile row has been created. Customer sessions cannot change this column; run the promotion as the project owner in SQL Editor. Reload the site or sign out and sign in again, then navigate directly to `/admin`; there is no visible Admin navigation link. Never expose a service-role key in browser code.
5. The Supabase URL and publishable key supplied by the owner are public frontend configuration, not credentials for bypassing RLS. If replacing them for another project, set `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` before the Vite build.

## Deployment

See [`DEPLOYMENT.md`](./DEPLOYMENT.md) for the Vercel setup, environment variables, SPA route rewrites, and pre-launch checklist. The included `vercel.json` supports direct visits to routes such as `/admin` and `/dashboard`.

## Development

Requirements: Node.js 20+ and pnpm 11+. From the project root:

```sh
pnpm install
pnpm dev
```

The managed Preview uses port 3000. Verify with `pnpm build` and `pnpm test`.

## Orders and payments

Customers must register/sign in before checkout. They provide their Free Fire Player ID and payment sender/transaction details, then send the exact amount using **bKash or Nagad Send Money to 01616859151**. A screenshot is optional and is uploaded to a private bucket. Never label this number as phone support. Duplicate transaction IDs are rejected by a unique database constraint. Admins inspect sender, transaction ID, amount and optional screenshot before changing status to Payment Verified or Processing/Completed. The status timeline never claims automatic verification.

## WhatsApp support

The public Contact & Support form opens WhatsApp with a prepared message to `+880 1616-859151` (`https://wa.me/8801616859151`). The visitor must review the draft and tap **Send** in WhatsApp; opening the draft does not deliver it. Support messages are not stored as site tickets. The same number remains the bKash/Nagad Send Money payment number, but is not phone-call support.

## Admin guide

Open `/admin` directly while signed in with an account whose `public.dhbd_profiles.role` is `admin`. The dashboard verifies the role through a database function, reads orders through a safe scoped RPC, and sends status/product changes through admin-checked RPCs. It supports filtering/search, order status review, product visibility and price edits, KPI summaries, and CSV export. CSV output uses quoted/escaped fields and UTF-8 so commas, quotes, and Unicode do not corrupt the file. Product cost and margin records reside in `product_pricing`, a separate admin-only table.

## Store policies and independent status

Diamond Hub BD is an independent digital top-up store and is not affiliated with or endorsed by Garena unless separately authorized. Refund requests are handled according to the store's verification and delivery policy; refunds are not promised automatically. Delivery estimates are not guarantees. Do not claim payment is automatically verified unless a real authorized payment API is integrated.

## Troubleshooting

- If the catalog or admin orders cannot load, verify the selected project URL/publishable key and that all security migrations plus `202612290000_store_upgrades.sql` are applied. The storefront still renders safe empty states if optional upgrade tables are not installed yet.
- If sign-up succeeds but email confirmation is enabled, open the confirmation email and return to the configured site URL.
- If `/admin` denies access, confirm the account exists in **Authentication → Users**, then run the role update above and verify `dhbd_profiles.role` is `admin` for the matching account. Reload the page to recheck the role.
- CSV export requires successful order retrieval; check Supabase policies/network errors if the dashboard cannot load rows.
