# Deploy Diamond Hub BD

## Before publishing

1. Confirm that the Supabase project belongs to you and that you are authorized to use it.
2. In Supabase SQL Editor, apply the six migrations in the order listed in `README.md` if they have not already been applied. Do not re-run schema migrations blindly on a production database; inspect the migration history first.
3. In Supabase Authentication → URL Configuration, set the production Site URL and add the production origin plus its auth callback paths to Redirect URLs.
4. Keep Row Level Security enabled. Never add a Supabase `service_role` or secret key to a `VITE_` variable or browser code.
5. Review the product catalog, displayed prices, payment number, policies, and support contact before accepting real orders.

## Vercel deployment

1. Push the project folder to a private or public GitHub repository you control. Do not commit `.env` files.
2. Import that repository in Vercel.
3. Use the project root as the Root Directory.
4. Framework preset: **Vite**.
5. Build command: `pnpm build`.
6. Output directory: `dist`.
7. Install command: `pnpm install --frozen-lockfile`.
8. Add these Production Environment Variables (and Preview variables only if you use a separate test Supabase project):
   - `VITE_SUPABASE_URL` = your Supabase project URL
   - `VITE_SUPABASE_ANON_KEY` = your Supabase publishable/anon key
9. Deploy. The included `vercel.json` rewrites client-side routes such as `/admin` and `/dashboard` to the Vite app entry point.
10. Add the final Vercel domain to Supabase Auth Redirect URLs, then test registration, login, logout, catalog loading, checkout validation, payment-proof upload, order tracking, and admin access. Use a test account and a test payment flow before accepting real orders.

## Important payment limitation

This project currently accepts bKash/Nagad manual payment submissions. An order starts as **Under Review**. No automatic payment verification or automatic top-up delivery is implemented. An authorized admin must verify the transaction and update order status.

## Admin account

Register the intended admin account first. Then, as the Supabase project owner, promote that exact account using the SQL in `README.md`. Never expose the service-role key in the frontend.

## Local checks

Use Node.js 20+ and pnpm 11+:

```sh
pnpm install --frozen-lockfile
pnpm test
pnpm build
pnpm dev
```
