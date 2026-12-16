-- Migração: Notificar usuários com perfil Gestão (gestor_ti) sempre que uma nova OS for aberta

CREATE OR REPLACE FUNCTION public.fn_notify_os_created()
RETURNS trigger AS $$
DECLARE
    v_hostname text;
    v_patrimonio text;
    v_aberto_por text;
BEGIN
    SELECT hostname, numero_patrimonio INTO v_hostname, v_patrimonio
    FROM public.ativos
    WHERE id = NEW.ativo_id;

    IF NEW.aberto_por IS NOT NULL THEN
        SELECT COALESCE(nome, email) INTO v_aberto_por
        FROM public.profiles
        WHERE id = NEW.aberto_por;
    END IF;

    INSERT INTO public.user_notifications (user_id, title, message, type)
    SELECT DISTINCT ur.user_id,
           'Nova OS #' || NEW.numero || ' aberta',
           'Ativo: ' || COALESCE(v_hostname, 'desconhecido') ||
           CASE WHEN v_patrimonio IS NOT NULL AND v_patrimonio <> '' THEN ' (Pat. ' || v_patrimonio || ')' ELSE '' END ||
           ' · Prioridade: ' || COALESCE(NEW.prioridade::text, 'media') ||
           CASE WHEN v_aberto_por IS NOT NULL THEN ' · Por: ' || v_aberto_por ELSE '' END ||
           ' — ' || LEFT(COALESCE(NEW.descricao_defeito, ''), 120),
           'os_new'
    FROM public.user_roles ur
    WHERE ur.role = 'gestor_ti';

    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER SET search_path = public;

DROP TRIGGER IF EXISTS tr_os_insert_notify ON public.ordens_servico;
CREATE TRIGGER tr_os_insert_notify
AFTER INSERT ON public.ordens_servico
FOR EACH ROW
EXECUTE FUNCTION public.fn_notify_os_created();

-- Garantir Realtime na tabela user_notifications para notificação instantânea no sino
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_publication_tables
        WHERE pubname = 'supabase_realtime'
          AND schemaname = 'public'
          AND tablename = 'user_notifications'
    ) THEN
        ALTER PUBLICATION supabase_realtime ADD TABLE public.user_notifications;
    END IF;
END $$;

NOTIFY pgrst, 'reload schema';
