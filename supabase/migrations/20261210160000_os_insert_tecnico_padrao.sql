-- Migração: Garantir que os perfis Admin, Gestão, Técnico e Padrão possam criar novas Ordens de Serviço
CREATE OR REPLACE FUNCTION public.can_create_os(_user_id uuid)
RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT public.has_role(_user_id, 'admin')
      OR public.has_role(_user_id, 'gestor_ti')
      OR public.has_role(_user_id, 'tecnico')
      OR public.has_role(_user_id, 'padrao');
$$;

DROP POLICY IF EXISTS "os_tecnico_insert" ON public.ordens_servico;
DROP POLICY IF EXISTS "os_create_insert" ON public.ordens_servico;
CREATE POLICY "os_create_insert" ON public.ordens_servico
  FOR INSERT TO authenticated
  WITH CHECK (public.can_create_os(auth.uid()));

NOTIFY pgrst, 'reload schema';
