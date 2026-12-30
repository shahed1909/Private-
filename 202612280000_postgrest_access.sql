-- PostgREST requires relation-level privileges for REST queries. Expose the
-- public product catalog (which must not contain costs/profit fields) while
-- keeping orders/payments behind the safe RPCs below.
DO $$
BEGIN
  IF EXISTS (
    SELECT 1
    FROM pg_attribute
    WHERE attrelid = 'public.products'::regclass
      AND attnum > 0
      AND NOT attisdropped
      AND attname ~* '(cost|profit|margin|wholesale|supplier|purchase)'
  ) THEN
    RAISE EXCEPTION 'Refusing public product SELECT while cost/profit columns exist on public.products';
  END IF;
END
$$;

REVOKE ALL PRIVILEGES ON TABLE public.products FROM PUBLIC, anon, authenticated;
REVOKE ALL PRIVILEGES ON TABLE public.orders, public.payments FROM PUBLIC, anon, authenticated;

-- Remove old column-level write/read grants as well as table grants.
DO $$
DECLARE
  c record;
  t text;
BEGIN
  FOR c IN
    SELECT attname
    FROM pg_attribute
    WHERE attrelid = 'public.products'::regclass
      AND attnum > 0
      AND NOT attisdropped
  LOOP
    EXECUTE format('REVOKE UPDATE (%I) ON TABLE public.products FROM PUBLIC, anon, authenticated', c.attname);
  END LOOP;

  FOREACH t IN ARRAY ARRAY['orders', 'payments'] LOOP
    FOR c IN
      SELECT attname
      FROM pg_attribute
      WHERE attrelid = format('public.%I', t)::regclass
        AND attnum > 0
        AND NOT attisdropped
    LOOP
      EXECUTE format('REVOKE SELECT (%I) ON TABLE public.%I FROM PUBLIC, anon, authenticated', c.attname, t);
      EXECUTE format('REVOKE UPDATE (%I) ON TABLE public.%I FROM PUBLIC, anon, authenticated', c.attname, t);
    END LOOP;
  END LOOP;
END
$$;

-- Products contain only public catalog fields; RLS still filters public rows.
GRANT SELECT ON TABLE public.products TO anon, authenticated;

-- Authenticated reads are scoped to the current user. Admins may request all
-- rows by passing NULL. Private internal/rejection notes are never returned.
CREATE OR REPLACE FUNCTION public.dhbd_list_orders(p_user_id uuid DEFAULT NULL)
RETURNS SETOF jsonb
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT
    jsonb_build_object(
      'id', o.id,
      'order_number', o.order_number,
      'user_id', o.user_id,
      'product_id', o.product_id,
      'product_name', o.product_name,
      'product_category', o.product_category,
      'player_id', o.player_id,
      'in_game_name', o.in_game_name,
      'customer_name', o.customer_name,
      'mobile', o.mobile,
      'email', o.email,
      'quantity', o.quantity,
      'unit_price', o.unit_price,
      'total_amount', o.total_amount,
      'special_note', o.special_note,
      'status', o.status,
      'customer_note', o.customer_note,
      'created_at', o.created_at,
      'updated_at', o.updated_at,
      'payments', COALESCE((
        SELECT jsonb_agg(
          jsonb_build_object(
            'method', p.method,
            'sender_mobile', p.sender_mobile,
            'transaction_id', p.transaction_id,
            'amount', p.amount,
            'status', p.status,
            'screenshot_path', p.screenshot_path
          ) ORDER BY p.created_at DESC
        )
        FROM public.payments AS p
        WHERE p.order_id = o.id
          AND p.user_id = o.user_id
      ), '[]'::jsonb)
    )
  FROM public.orders AS o
  WHERE auth.uid() IS NOT NULL
    AND (
      o.user_id = auth.uid()
      OR (p_user_id IS NULL AND public.dhbd_is_admin())
    )
    AND (
      p_user_id IS NULL
      OR p_user_id = auth.uid()
      OR public.dhbd_is_admin()
    )
  ORDER BY o.created_at DESC
  LIMIT 1000;
$$;
REVOKE ALL ON FUNCTION public.dhbd_list_orders(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dhbd_list_orders(uuid) TO authenticated;

-- One atomic, audited admin operation updates an order and its payment status.
CREATE OR REPLACE FUNCTION public.dhbd_admin_update_order_status(
  p_order_id uuid,
  p_status text
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order_number text;
BEGIN
  IF auth.uid() IS NULL OR NOT public.dhbd_is_admin() THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;

  IF p_status IS NULL OR p_status NOT IN (
    'pending_payment','payment_submitted','under_review','payment_verified',
    'processing','completed','rejected','cancelled','refunded'
  ) THEN
    RAISE EXCEPTION 'Invalid order status';
  END IF;

  SELECT o.order_number INTO v_order_number
  FROM public.orders AS o
  WHERE o.id = p_order_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Order not found' USING ERRCODE = 'P0002';
  END IF;

  UPDATE public.orders
  SET status = p_status
  WHERE id = p_order_id;

  UPDATE public.payments
  SET status = CASE
      WHEN p_status IN ('payment_verified','processing','completed') THEN 'verified'
      WHEN p_status = 'rejected' THEN 'rejected'
      WHEN p_status = 'refunded' THEN 'refunded'
      ELSE 'under_review'
    END,
    verified_at = CASE
      WHEN p_status = 'payment_verified' THEN now()
      ELSE verified_at
    END
  WHERE order_id = p_order_id;

  INSERT INTO public.admin_activity_logs (admin_id, action, entity_type, entity_id, details)
  VALUES (auth.uid(), 'status:' || p_status, 'order', p_order_id,
          jsonb_build_object('order_number', v_order_number));
END
$$;
REVOKE ALL ON FUNCTION public.dhbd_admin_update_order_status(uuid, text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dhbd_admin_update_order_status(uuid, text) TO authenticated;

-- Product price/availability changes stay limited to admins and are audited.
CREATE OR REPLACE FUNCTION public.dhbd_admin_update_product(
  p_product_id uuid,
  p_price numeric DEFAULT NULL,
  p_is_available boolean DEFAULT NULL
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL OR NOT public.dhbd_is_admin() THEN
    RAISE EXCEPTION 'Admin access required' USING ERRCODE = '42501';
  END IF;
  IF p_price IS NULL AND p_is_available IS NULL THEN
    RAISE EXCEPTION 'Provide a price or availability change';
  END IF;
  IF p_price IS NOT NULL AND p_price <= 0 THEN
    RAISE EXCEPTION 'Price must be greater than zero';
  END IF;

  UPDATE public.products
  SET price = COALESCE(p_price, price),
      is_available = COALESCE(p_is_available, is_available)
  WHERE id = p_product_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Product not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO public.admin_activity_logs (admin_id, action, entity_type, entity_id, details)
  VALUES (
    auth.uid(),
    CASE WHEN p_price IS NOT NULL THEN 'product_price_updated' ELSE 'product_availability_updated' END,
    'product',
    p_product_id,
    jsonb_build_object('price', p_price, 'is_available', p_is_available)
  );
END
$$;
REVOKE ALL ON FUNCTION public.dhbd_admin_update_product(uuid, numeric, boolean) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dhbd_admin_update_product(uuid, numeric, boolean) TO authenticated;
