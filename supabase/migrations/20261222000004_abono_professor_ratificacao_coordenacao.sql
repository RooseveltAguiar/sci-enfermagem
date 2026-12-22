-- SCI · Pacote 04 · Abono só pelo professor do campo; ratificação só pela coordenação
-- Decisão do usuário (2026-12-22): "vamos deixar somente o professor" registrar o
-- abono; ratificação "Só a coordenação".
-- Achados: nenhum trigger mudava o status da frequência ao criar abono ou
-- ratificação (status só mudava em dado montado à mão); fn_criar_abono deixava
-- qualquer professor abonar falta de qualquer campo; o app só oferecia o abono
-- ao aluno, que o banco recusa.
-- As duas funções abaixo fazem cada fluxo numa transação só.

-- 0. Perfil para as regras de leitura (RLS)
-- Achado (2026-12-22): 24 policies e 5 funções de relatório leem o perfil de
-- auth.jwt() -> app_metadata ->> 'perfil'. Esse campo só existe nas 4 contas de
-- teste (preenchido à mão). Usuário criado pela Edge Function criar-usuario não o
-- tem, e ficaria sem ler frequências, atividades, abonos etc. Passa a ler da
-- tabela usuarios (fonte única, já respeita ativo e deleted_at), como auth_get_perfil().
CREATE OR REPLACE FUNCTION public.auth_get_perfil_jwt()
RETURNS text
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $$
  SELECT public.auth_get_perfil()::text;
$$;

-- 1. Professor registra o abono (falta ausente ou rejeitada, campo dele)
CREATE OR REPLACE FUNCTION public.fn_registrar_abono(
  p_frequencia_id uuid,
  p_justificativa text,
  p_nome_arquivo text,
  p_caminho_referencia text,
  p_mime_type text,
  p_tamanho_bytes integer
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_freq public.frequencias%ROWTYPE;
  v_campo uuid;
  v_abono uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'SCI: não autenticado.' USING ERRCODE = '42501';
  END IF;
  IF public.auth_get_perfil() IS DISTINCT FROM 'professor'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: apenas o professor do campo registra abono.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_freq FROM public.frequencias WHERE id = p_frequencia_id FOR UPDATE;
  IF NOT FOUND OR v_freq.deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'SCI: frequência não encontrada.' USING ERRCODE = 'P0002';
  END IF;

  SELECT al.campo_id INTO v_campo FROM public.alocacoes_alunos al WHERE al.id = v_freq.alocacao_id;
  IF v_campo IS NULL OR NOT public.auth_professor_do_campo(v_campo) THEN
    RAISE EXCEPTION 'SCI: você não é professor do campo desta frequência.' USING ERRCODE = '42501';
  END IF;

  IF v_freq.status NOT IN ('ausente'::status_frequencia_enum, 'rejeitado'::status_frequencia_enum) THEN
    RAISE EXCEPTION 'SCI: só é possível abonar falta ou presença rejeitada.' USING ERRCODE = 'P0001';
  END IF;

  IF p_justificativa IS NULL OR length(trim(p_justificativa)) < 50 THEN
    RAISE EXCEPTION 'SCI: a justificativa precisa de pelo menos 50 caracteres.' USING ERRCODE = 'P0001';
  END IF;

  IF p_caminho_referencia IS NULL OR p_caminho_referencia NOT LIKE v_uid::text || '/%' THEN
    RAISE EXCEPTION 'SCI: documento do abono inválido.' USING ERRCODE = 'P0001';
  END IF;
  IF p_mime_type NOT IN ('application/pdf', 'image/jpeg', 'image/png')
     OR p_tamanho_bytes IS NULL OR p_tamanho_bytes <= 0 OR p_tamanho_bytes > 5242880 THEN
    RAISE EXCEPTION 'SCI: envie um PDF, JPG ou PNG de até 5 MB.' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.abonos (frequencia_id, abonado_por, justificativa, created_by)
  VALUES (p_frequencia_id, v_uid, trim(p_justificativa), v_uid)
  RETURNING id INTO v_abono;

  INSERT INTO public.documentos_abono
    (abono_id, nome_arquivo, caminho_referencia, mime_type, tamanho_bytes, created_by)
  VALUES (v_abono, p_nome_arquivo, p_caminho_referencia, p_mime_type, p_tamanho_bytes, v_uid);

  UPDATE public.frequencias
  SET status = 'abonado_pend_ratificacao'::status_frequencia_enum,
      updated_by = v_uid
  WHERE id = p_frequencia_id;

  RETURN v_abono;
END;
$$;

-- 2. Coordenação ratifica ou recusa o abono
CREATE OR REPLACE FUNCTION public.fn_ratificar_abono(
  p_frequencia_id uuid,
  p_decisao text,
  p_justificativa text DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_freq public.frequencias%ROWTYPE;
  v_rat uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'SCI: não autenticado.' USING ERRCODE = '42501';
  END IF;
  IF public.auth_get_perfil() IS DISTINCT FROM 'coordenacao'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: apenas a coordenação ratifica abono.' USING ERRCODE = '42501';
  END IF;
  IF p_decisao NOT IN ('ratificado', 'recusado') THEN
    RAISE EXCEPTION 'SCI: decisão inválida.' USING ERRCODE = 'P0001';
  END IF;
  IF p_decisao = 'recusado' AND (p_justificativa IS NULL OR length(trim(p_justificativa)) < 20) THEN
    RAISE EXCEPTION 'SCI: a recusa precisa de justificativa com pelo menos 20 caracteres.' USING ERRCODE = 'P0001';
  END IF;

  SELECT * INTO v_freq FROM public.frequencias WHERE id = p_frequencia_id FOR UPDATE;
  IF NOT FOUND OR v_freq.deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'SCI: frequência não encontrada.' USING ERRCODE = 'P0002';
  END IF;
  IF v_freq.status IS DISTINCT FROM 'abonado_pend_ratificacao'::status_frequencia_enum THEN
    RAISE EXCEPTION 'SCI: esta frequência não tem abono pendente de ratificação.' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.ratificacoes (frequencia_id, ratificado_por, decisao, justificativa, created_by)
  VALUES (p_frequencia_id, v_uid, p_decisao::decisao_ratificacao_enum, NULLIF(trim(p_justificativa), ''), v_uid)
  RETURNING id INTO v_rat;

  UPDATE public.frequencias
  SET status = CASE WHEN p_decisao = 'ratificado'
                    THEN 'ratificado'::status_frequencia_enum
                    ELSE 'rejeitado'::status_frequencia_enum END,
      updated_by = v_uid
  WHERE id = p_frequencia_id;

  RETURN v_rat;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.fn_registrar_abono(uuid, text, text, text, text, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_registrar_abono(uuid, text, text, text, text, integer) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.fn_ratificar_abono(uuid, text, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_ratificar_abono(uuid, text, text) TO authenticated, service_role;

-- 3. Caminho antigo fechado: fn_criar_abono não muda status e não limita o professor
REVOKE EXECUTE ON FUNCTION public.fn_criar_abono(uuid, text, character varying, text, character varying, integer) FROM PUBLIC, anon, authenticated;

-- 4. Inserts diretos: abono só pelas funções acima (ninguém insere direto pelo app)
DROP POLICY IF EXISTS "abonos: insert" ON public.abonos;
DROP POLICY IF EXISTS "docs_abono: insert" ON public.documentos_abono;
DROP POLICY IF EXISTS "ratificacoes: insert" ON public.ratificacoes;

-- 5. Regras de perfil alinhadas à decisão
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_abonador()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_perfil perfil_ator_enum;
BEGIN
  SELECT perfil INTO v_perfil FROM public.usuarios WHERE id = NEW.abonado_por;
  IF v_perfil IS DISTINCT FROM 'professor'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: abonos.abonado_por deve ter perfil ''professor''. Perfil encontrado: %', v_perfil;
  END IF;
  RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION public.fn_valida_perfil_ratificador()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public' AS $$
DECLARE v_perfil perfil_ator_enum;
BEGIN
  SELECT perfil INTO v_perfil FROM public.usuarios WHERE id = NEW.ratificado_por;
  IF v_perfil IS DISTINCT FROM 'coordenacao'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: ratificacoes.ratificado_por deve ter perfil ''coordenacao''. Perfil encontrado: %', v_perfil;
  END IF;
  RETURN NEW;
END;
$$;

-- 6. Storage: só o professor envia documento de abono, e só na própria pasta
DROP POLICY IF EXISTS "documentos-abono: insert" ON storage.objects;
CREATE POLICY "documentos-abono: insert" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (
    bucket_id = 'documentos-abono'
    AND public.auth_get_perfil() = 'professor'::perfil_ator_enum
    AND (storage.foldername(name))[1] = auth.uid()::text
  );
