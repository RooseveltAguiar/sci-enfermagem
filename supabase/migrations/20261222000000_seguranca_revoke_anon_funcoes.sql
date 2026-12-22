-- SCI · Pacote 01 · Segurança das funções do schema public
-- Data: 2026-12-22
-- Achado: o PUBLIC tinha EXECUTE em todas as funções do schema public
-- (acl "=X/postgres"), então o papel anon (chave pública do app, sem login)
-- executava 38 funções SECURITY DEFINER pela /rest/v1/rpc. A mais grave:
-- fn_lancar_banco_horas, que não confere auth.uid() e grava no banco de horas.
--
-- O que muda:
--   1. Tira EXECUTE de PUBLIC e anon em todas as funções do public que NÃO
--      pertencem a extensões (PostGIS fica como está).
--   2. Devolve EXECUTE ao authenticated nessas mesmas funções (o app logado
--      continua funcionando igual), exceto fn_lancar_banco_horas.
--   3. Os dois triggers que chamam fn_lancar_banco_horas passam a ser
--      SECURITY DEFINER, para continuarem funcionando sem o authenticated
--      ter EXECUTE nela.
--   4. Funções criadas daqui em diante não nascem mais abertas para PUBLIC.
--
-- Aplicar em um único bloco. NÃO usar supabase db push/reset neste projeto.

BEGIN;

DO $$
DECLARE
  r record;
BEGIN
  FOR r IN
    SELECT p.oid::regprocedure AS fn
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    LEFT JOIN pg_depend d ON d.objid = p.oid AND d.deptype = 'e'
    WHERE n.nspname = 'public'
      AND d.objid IS NULL
  LOOP
    EXECUTE format('REVOKE EXECUTE ON FUNCTION %s FROM PUBLIC, anon', r.fn);
    EXECUTE format('GRANT EXECUTE ON FUNCTION %s TO authenticated, service_role', r.fn);
  END LOOP;
END $$;

-- Triggers que chamam fn_lancar_banco_horas passam a rodar como dono
ALTER FUNCTION public.fn_processar_checkout_banco_horas() SECURITY DEFINER;
ALTER FUNCTION public.fn_processar_ausencia_banco_horas() SECURITY DEFINER;

-- Banco de horas só por trigger/cron, nunca por chamada direta do app
REVOKE EXECUTE ON FUNCTION public.fn_lancar_banco_horas(uuid, uuid, numeric, date)
  FROM authenticated;

-- Funções novas não nascem abertas
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

COMMIT;
