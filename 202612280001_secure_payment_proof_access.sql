-- Maintain private proof upload/view behavior without granting direct reads
-- on the orders table to PostgREST roles.
CREATE OR REPLACE FUNCTION public.dhbd_can_upload_payment_proof(p_path text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order_id uuid;
BEGIN
  IF auth.uid() IS NULL OR p_path IS NULL THEN
    RETURN false;
  END IF;
  BEGIN
    v_order_id := split_part(p_path, '/', 1)::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RETURN false;
  END;
  RETURN EXISTS (
    SELECT 1 FROM public.orders AS o
    WHERE o.id = v_order_id
      AND o.user_id = auth.uid()
      AND o.status = 'under_review'
  );
END
$$;

CREATE OR REPLACE FUNCTION public.dhbd_can_read_payment_proof(p_path text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_order_id uuid;
BEGIN
  IF auth.uid() IS NULL OR p_path IS NULL THEN
    RETURN false;
  END IF;
  BEGIN
    v_order_id := split_part(p_path, '/', 1)::uuid;
  EXCEPTION WHEN invalid_text_representation THEN
    RETURN false;
  END;
  RETURN public.dhbd_is_admin() OR EXISTS (
    SELECT 1 FROM public.orders AS o
    WHERE o.id = v_order_id
      AND o.user_id = auth.uid()
  );
END
$$;

REVOKE ALL ON FUNCTION public.dhbd_can_upload_payment_proof(text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.dhbd_can_read_payment_proof(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.dhbd_can_upload_payment_proof(text) TO authenticated;
GRANT EXECUTE ON FUNCTION public.dhbd_can_read_payment_proof(text) TO authenticated;

DROP POLICY IF EXISTS "order owner upload payment proof" ON storage.objects;
CREATE POLICY "order owner upload payment proof" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'payment-proofs'
    AND public.dhbd_can_upload_payment_proof(name)
  );

DROP POLICY IF EXISTS "owner or admin read payment proof" ON storage.objects;
CREATE POLICY "owner or admin read payment proof" ON storage.objects
  FOR SELECT TO authenticated
  USING (
    bucket_id = 'payment-proofs'
    AND public.dhbd_can_read_payment_proof(name)
  );
