-- Add a visible profile role while preventing customer sessions from changing it.
-- Existing trusted app_metadata admins are migrated to the new profile role.
ALTER TABLE public.dhbd_profiles
  ADD COLUMN IF NOT EXISTS role text NOT NULL DEFAULT 'customer';

ALTER TABLE public.dhbd_profiles
  ALTER COLUMN role SET DEFAULT 'customer';
UPDATE public.dhbd_profiles
  SET role = 'customer'
  WHERE role IS NULL;
ALTER TABLE public.dhbd_profiles
  ALTER COLUMN role SET NOT NULL;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1
    FROM pg_constraint
    WHERE conrelid = 'public.dhbd_profiles'::regclass
      AND conname = 'dhbd_profiles_role_check'
  ) THEN
    ALTER TABLE public.dhbd_profiles
      ADD CONSTRAINT dhbd_profiles_role_check CHECK (role IN ('customer', 'admin'));
  END IF;
END
$$;

UPDATE public.dhbd_profiles AS p
SET role = 'admin'
FROM auth.users AS u
WHERE u.id = p.id
  AND u.raw_app_meta_data->>'role' = 'admin';

CREATE OR REPLACE FUNCTION public.dhbd_is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, auth
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.dhbd_profiles
    WHERE id = auth.uid()
      AND role = 'admin'
  );
$$;
REVOKE ALL ON FUNCTION public.dhbd_is_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.dhbd_is_admin() TO anon, authenticated;

-- Clear broad client access and re-grant only safe profile operations.
REVOKE ALL PRIVILEGES ON TABLE public.dhbd_profiles FROM PUBLIC, anon, authenticated;
REVOKE UPDATE (role) ON TABLE public.dhbd_profiles FROM PUBLIC, anon, authenticated;
GRANT SELECT ON TABLE public.dhbd_profiles TO authenticated;
GRANT UPDATE (full_name, mobile) ON TABLE public.dhbd_profiles TO authenticated;
