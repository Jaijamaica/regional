CREATE OR REPLACE FUNCTION public.get_applicant_interviewers(p_applicant_id uuid)
RETURNS TABLE (id uuid, email text, role text)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  WITH current_office AS (
    SELECT p.office_id::text AS office_id
    FROM public.profiles p
    WHERE p.id = auth.uid()
  ),
  office_members AS (
    SELECT p.id, u.email::text AS email, p.role::text AS role
    FROM public.profiles p
    JOIN auth.users u ON u.id = p.id
    WHERE p.office_id::text = (SELECT office_id FROM current_office)
      AND p.role::text <> 'superadmin'
  ),
  historical_interviewers AS (
    SELECT DISTINCT i.user_id AS id, u.email::text AS email,
      COALESCE(p.role::text, 'member') AS role
    FROM public.interviews i
    JOIN auth.users u ON u.id = i.user_id
    LEFT JOIN public.profiles p ON p.id = i.user_id
    WHERE i.applicant_id = p_applicant_id
      AND i.office_id::text = (SELECT office_id FROM current_office)
      AND i.user_id IS NOT NULL
      AND COALESCE(p.role::text, 'member') <> 'superadmin'
  )
  SELECT id, email, role FROM office_members
  UNION
  SELECT id, email, role FROM historical_interviewers;
$$;

REVOKE ALL ON FUNCTION public.get_applicant_interviewers(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.get_applicant_interviewers(uuid) TO authenticated;

NOTIFY pgrst, 'reload schema';
