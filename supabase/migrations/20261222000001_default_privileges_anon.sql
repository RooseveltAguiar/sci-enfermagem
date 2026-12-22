-- SCI · Pacote 01b · Correção do Pacote 01
-- O ALTER DEFAULT PRIVILEGES do pacote 01 tirou só o PUBLIC, mas o Supabase
-- concede EXECUTE ao anon de forma explícita nas funções novas criadas por
-- postgres no schema public. Sem isto, toda função criada daqui em diante
-- volta a nascer executável sem login.
ALTER DEFAULT PRIVILEGES FOR ROLE postgres IN SCHEMA public
  REVOKE EXECUTE ON FUNCTIONS FROM anon;
