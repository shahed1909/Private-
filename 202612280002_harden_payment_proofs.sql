-- Harden payment proof attachment: only a single safe filename directly under
-- the authenticated customer's own order UUID is accepted.
CREATE OR REPLACE FUNCTION public.dhbd_attach_payment_proof(p_order_id uuid, p_path text)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Sign in to attach a payment screenshot' USING ERRCODE = '42501';
  END IF;

  IF p_order_id IS NULL OR p_path IS NULL
     OR p_path !~ ('^' || p_order_id::text || '/[A-Za-z0-9][A-Za-z0-9._-]{0,180}$') THEN
    RAISE EXCEPTION 'Invalid payment proof path';
  END IF;

  IF NOT EXISTS (
    SELECT 1
    FROM public.orders AS o
    JOIN public.payments AS p ON p.order_id = o.id AND p.user_id = o.user_id
    JOIN storage.objects AS so ON so.bucket_id = 'payment-proofs' AND so.name = p_path
    WHERE o.id = p_order_id
      AND o.user_id = auth.uid()
      AND o.status = 'under_review'
      AND p.status = 'under_review'
  ) THEN
    RAISE EXCEPTION 'Payment screenshot not found or order is not eligible';
  END IF;

  UPDATE public.payments AS p
  SET screenshot_path = p_path
  FROM public.orders AS o
  WHERE o.id = p_order_id
    AND o.user_id = auth.uid()
    AND o.status = 'under_review'
    AND p.order_id = o.id
    AND p.user_id = auth.uid()
    AND p.status = 'under_review';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Payment record not found or no longer accepts proof';
  END IF;
END;
$$;

REVOKE ALL ON FUNCTION public.dhbd_attach_payment_proof(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.dhbd_attach_payment_proof(uuid, text) TO authenticated;
