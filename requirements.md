# Diamond Hub BD — Product Requirements

## Product and audience
A responsive Free Fire digital top-up storefront for customers in Bangladesh. Currency is Bangladeshi Taka (৳). Visual direction: premium futuristic gaming, deep black/navy, red/gold/cyan accents, a restrained CSS 3D black-hole/starfield backdrop, mobile-first, accessible contrast and Bengali-friendly typography. Respect reduced-motion preferences. The store is independent and must not imply Garena affiliation.

## Customer experience
- Public home/catalog with diamond, weekly membership, and monthly membership products, visible prices, delivery estimates, availability, and clear purchase CTAs.
- Account registration and email/password login through the supplied Supabase project. An authenticated session is required before submitting an order; preserve the selected product when redirecting through login.
- Checkout captures name, Bangladesh mobile, optional email/in-game name/note, Free Fire Player ID, product and quantity, payment method (bKash or Nagad only), sender number, transaction ID, payment amount, confirmation, and optional screenshot.
- Payment instructions identify 01616859151 as the bKash/Nagad Send Money payment number. The same number may be used for WhatsApp support messages, but is not phone-call support. Payment is manual: every submitted order/payment remains Under Review until an admin verifies it. No automatic verification claims.
- Confirmation and tracking by order ID; account dashboard lists owned orders, statuses and receipt/export options.
- Public WhatsApp support form builds a prefilled chat to 01616859151; the customer reviews it and taps Send in WhatsApp. The form does not claim automatic message delivery and does not store a ticket in the site database.
- Informational FAQ, contact, terms, privacy, refund, delivery and payment policy content; refund messaging does not promise automatic refunds.

## Administration
- `/admin` is available only by direct route to authenticated Supabase users whose `public.dhbd_profiles.role` is `admin`; do not show a visible Admin navigation link. The role is assigned through Supabase SQL Editor and cannot be changed by customer sessions.
- Live order table with search/filter/status, order details, transaction/payment review, status update, customer/internal notes where supported, product management/pricing/availability, basic sales/order summaries, and CSV export.
- CSV export is client-side from rows already authorized and loaded; proper quoting/escaping, UTF-8 BOM, Blob URL lifecycle and an explicit error message if data retrieval fails. Never export unauthorized data.
- Product costs/profit configuration are admin-only and excluded from customer queries and UI.

## Supabase/data expectations
- Supabase Auth for customers and RLS-protected tables for profiles, products, orders, payments, FAQs/settings/reviews/support data as included in the MVP schema.
- Installable SQL migrations and seed data are provided. RLS is enabled on every customer/admin data table; customer access is scoped to their own profile/orders/payments; product catalog is public for enabled products; admin policies use the `dhbd_is_admin()` database function and the protected profile role.
- Use only the supplied Supabase URL and publishable key in browser configuration. Never expose a service-role key. Admin assignment occurs through a deliberate Supabase SQL Editor update after the target account exists.
- Test and development must not create or alter real production customer/order records.

## Payment, legal and limits
- Only bKash and Nagad. Manual verification only, on payment number 01616859151.
- Clearly disclose independent-store status and that service is subject to verification and delivery policy.
- No card, PayPal, crypto, Rocket, bank-transfer, or unsupported automated gateway.
- No real money movement, SMS/email automation, payment API verification, or screenshot-upload storage is promised unless separately configured.

## Quality and delivery
- Build a usable, responsive Webdev project with stable routes, accessible forms, loading/error/empty states and a working preview.
- Include README/setup guide, admin guide, SQL migration/seed, and safe environment example.
- Run project diagnostics, production build, and automated tests for pricing, validation, order state transitions where modeled, and CSV escaping/export serialization. Verify public routes, manifest, metadata, and preview HTTP response.
- Leave unpublished unless the owner separately requests publication.
