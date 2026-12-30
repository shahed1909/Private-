# Diamond Hub BD — Architecture & Design

## Architecture
- Frontend: React + TypeScript + Vite single-page application, responsive layouts and stable client routes. Keep route metadata in source; render meaningful public shell/content immediately and use route-specific metadata where applicable.
- Persistence and identity: Supabase JS browser client using only `VITE_SUPABASE_URL` and `VITE_SUPABASE_ANON_KEY` (the publishable key). Customer sessions use Supabase Auth. PostgreSQL schema, seeds, grants, and RLS are versioned in `supabase/migrations/`; public catalog reads use relation-level `products` SELECT with RLS, while order reads and sensitive writes use narrowly scoped security-definer RPCs. No server-role credential is shipped to the browser.
- Authorization: the admin UI checks the authenticated session against the `dhbd_is_admin()` RPC, which reads `public.dhbd_profiles.role`; PostgreSQL RLS calls the same function for admin operations. Customer sessions cannot update the role column. Provision an administrator only after account registration, through a deliberate Supabase SQL Editor update. UI checks are not considered security controls.
- Order/payment boundary: order and payment submission is a customer-authenticated RPC with server-side/database validation, unique transaction ID protection, and an Under Review status. `dhbd_list_orders` returns only safe fields for the authenticated customer or an admin; direct browser reads of `orders`/`payments` stay revoked. Admin order-status and product price/availability changes run through admin-checked, audited RPCs. Private proof storage uses narrow owner/admin helper checks rather than direct order-table reads. No payment gateway or automated verification is implemented.
- Data model: `dhbd_profiles` (including protected role), `products`, `orders`, `payments`, `faqs`, `reviews`, `support_tickets`, `site_settings`, `admin_activity_logs`, and admin-only `product_pricing`. Product SELECT is safe only while the public `products` schema contains no cost/profit fields; internal order notes and payment rejection reasons are not returned by the order RPC. WhatsApp support drafts are handed off to the customer's WhatsApp client and are not stored as site tickets.
- Support handoff: a public contact form creates a prefilled `wa.me` message for the owner’s WhatsApp number. Opening WhatsApp does not send the message; the customer must review and tap Send. Do not claim delivery or silently post ticket contents to the database.
- Runtime: platform-managed Webdev Vite command on port 3000. `.env.example` documents public Supabase settings; `.env.local` is ignored and is not committed.

## Visual system
- **Design Movement**: Neo-futurist arcade commerce, expressed as an editorial premium shop rather than a busy game HUD.
- **Core Principles**: (1) fast purchase discovery, (2) trust and payment clarity, (3) compact readable hierarchy on phones, (4) motion used sparingly to signal quality.
- **Color Philosophy**: ink/navy grounds the interface; sharp cyan signals interactivity and digital speed; amber-gold gives diamonds premium warmth; red is reserved for alerts and important states. Surfaces use subtle glass and thin luminous edges, with high-contrast text.
- **Layout Paradigm**: asymmetrical hero with oversized headline and a floating CSS-built 3D diamond; subsequent product categories become horizontal, scannable bands with compact cards and clear price/CTA alignment; account/admin layouts prioritize data density over decoration.
- **Signature Elements**: a faceted CSS diamond with slow float/rotation, thin cyan-gold orbital arcs, and tiny technical eyebrow labels with tracking.
- **Interaction Philosophy**: direct, responsive buttons, clear disabled/loading states, keyboard-operable dialogs and toasts; never gate price/payment instructions behind visual effects.
- **Animation**: CSS-only layered starfield, slowly rotating black-hole/accretion-disk rings, and soft cyan/amber nebula glows behind the content; keep contrast subtle, use transform/opacity for movement, respect reduced-motion preferences, and avoid continuous movement in admin tables.
- **Typography System**: Inter for Latin headings/body with system sans fallback; Noto Sans Bengali fallback for Bengali text; bold condensed-like display scale built with weight and tracking rather than hard-to-read novelty fonts.
- **Brand Essence**: a clear, fast top-up desk for Bangladesh Free Fire players; trustworthy, energetic, precise.
- **Brand Voice**: concise, confident and helpful. Example: “Top up, then get back in the fight.” / “Your payment is reviewed by a real person before delivery.”
- **Wordmark & Logo**: a small four-facet cyan/amber crystal mark paired with the Diamond Hub BD wordmark; avoid game-owned emblems.
- **Signature Brand Color**: electric cyan `#59E5FF`, reserved for interactive highlights and the signature crystal.

## Application structure
- `/` home/catalog, `/packages` catalog, `/login`, `/register`, `/checkout`, `/track`, `/dashboard`, `/admin`, plus `/policies/:slug` and a not-found route.
- Shared Supabase client, auth context, product/order/payment data services, role guard, validators and CSV utility. Keep `/admin` route protected but omit visible Admin navigation links; the owner enters it directly. Support is a public WhatsApp click-to-chat handoff.
- Persistent tests cover form/data validation and the CSV escaping/export regression.
