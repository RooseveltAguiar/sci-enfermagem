-- Pacote 07: rejeição da presença pelo supervisor vira RPC atômica.
-- Antes: o app só inseria em rejeicoes e frequencias.status ficava em pendente_validacao.

CREATE OR REPLACE FUNCTION public.fn_rejeitar_frequencia(
  p_frequencia_id uuid,
  p_justificativa text
) RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
DECLARE
  v_uid uuid := auth.uid();
  v_freq public.frequencias%ROWTYPE;
  v_campo uuid;
  v_rej uuid;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'SCI: não autenticado.' USING ERRCODE = '42501';
  END IF;
  IF public.auth_get_perfil() IS DISTINCT FROM 'supervisor'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: apenas o supervisor do campo rejeita presença.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_freq FROM public.frequencias WHERE id = p_frequencia_id FOR UPDATE;
  IF NOT FOUND OR v_freq.deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'SCI: frequência não encontrada.' USING ERRCODE = 'P0002';
  END IF;

  SELECT al.campo_id INTO v_campo FROM public.alocacoes_alunos al WHERE al.id = v_freq.alocacao_id;
  IF v_campo IS NULL OR NOT public.auth_supervisiona_campo(v_campo) THEN
    RAISE EXCEPTION 'SCI: você não supervisiona o campo desta frequência.' USING ERRCODE = '42501';
  END IF;

  IF v_freq.status IS DISTINCT FROM 'pendente_validacao'::status_frequencia_enum THEN
    RAISE EXCEPTION 'SCI: só é possível rejeitar presença pendente de validação.' USING ERRCODE = 'P0001';
  END IF;

  IF p_justificativa IS NULL OR length(trim(p_justificativa)) < 20 THEN
    RAISE EXCEPTION 'SCI: a justificativa precisa de pelo menos 20 caracteres.' USING ERRCODE = 'P0001';
  END IF;

  INSERT INTO public.rejeicoes (frequencia_id, rejeitado_por, etapa, justificativa, created_by)
  VALUES (p_frequencia_id, v_uid, 'validacao'::etapa_rejeicao_enum, trim(p_justificativa), v_uid)
  RETURNING id INTO v_rej;

  UPDATE public.frequencias
  SET status = 'rejeitado'::status_frequencia_enum,
      updated_by = v_uid
  WHERE id = p_frequencia_id;

  RETURN v_rej;
END;
$function$;

REVOKE ALL ON FUNCTION public.fn_rejeitar_frequencia(uuid, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_rejeitar_frequencia(uuid, text) TO authenticated;

-- Insert direto do supervisor em rejeicoes deixa de existir: só pela RPC
-- (a policy antiga não conferia campo nem rejeitado_por = auth.uid()).
DROP POLICY IF EXISTS "rejeicoes: insert supervisor" ON public.rejeicoes;
