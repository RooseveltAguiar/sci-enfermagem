-- SCI · Pacote 02 · Check-out do aluno por RPC
-- Achado (2026-12-22): frequencias não tem policy de UPDATE para o perfil
-- aluno. O check-out só gravava porque o app entrava escondido como
-- coordenação (frequencia_provider.dart, registrarCheckout). Esta função dá ao
-- aluno exatamente o check-out da própria frequência de hoje, e nada mais.
--
-- Regras:
--   - só o próprio aluno (auth.uid() = aluno_id), perfil aluno;
--   - só frequência de hoje (fuso America/Fortaleza), não excluída;
--   - só se ainda não houver check-out;
--   - horário de saída do servidor é sempre now(), nunca do cliente;
--   - triggers existentes continuam valendo (raio GPS de saída, confiança
--     GPS, banco de horas no AFTER UPDATE).

CREATE OR REPLACE FUNCTION public.fn_registrar_checkout(
  p_frequencia_id uuid,
  p_gps_disponivel boolean,
  p_lat numeric DEFAULT NULL,
  p_lng numeric DEFAULT NULL,
  p_distancia_metros numeric DEFAULT NULL,
  p_precisao_metros numeric DEFAULT NULL,
  p_mock_location boolean DEFAULT false,
  p_velocidade_ms numeric DEFAULT NULL,
  p_altitude_metros numeric DEFAULT NULL,
  p_timestamp_cliente timestamptz DEFAULT NULL
)
RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public'
AS $$
DECLARE
  v_uid uuid := auth.uid();
  v_freq public.frequencias%ROWTYPE;
BEGIN
  IF v_uid IS NULL THEN
    RAISE EXCEPTION 'SCI: não autenticado.' USING ERRCODE = '42501';
  END IF;

  IF public.auth_get_perfil() IS DISTINCT FROM 'aluno'::perfil_ator_enum THEN
    RAISE EXCEPTION 'SCI: apenas o aluno registra o próprio check-out.' USING ERRCODE = '42501';
  END IF;

  SELECT * INTO v_freq
  FROM public.frequencias
  WHERE id = p_frequencia_id
  FOR UPDATE;

  IF NOT FOUND OR v_freq.aluno_id IS DISTINCT FROM v_uid OR v_freq.deleted_at IS NOT NULL THEN
    RAISE EXCEPTION 'SCI: frequência não encontrada para este aluno.' USING ERRCODE = 'P0002';
  END IF;

  IF v_freq.data_registro IS DISTINCT FROM (now() AT TIME ZONE 'America/Fortaleza')::date THEN
    RAISE EXCEPTION 'SCI: check-out só é permitido no dia do registro.' USING ERRCODE = 'P0001';
  END IF;

  IF v_freq.timestamp_saida_servidor IS NOT NULL THEN
    RAISE EXCEPTION 'SCI: check-out já registrado para esta frequência.' USING ERRCODE = 'P0001';
  END IF;

  UPDATE public.frequencias
  SET lat_saida                     = CASE WHEN p_gps_disponivel THEN p_lat END,
      lng_saida                     = CASE WHEN p_gps_disponivel THEN p_lng END,
      gps_saida_disponivel          = p_gps_disponivel,
      distancia_saida_metros        = p_distancia_metros,
      gps_saida_precisao_metros     = p_precisao_metros,
      mock_location_saida_detectado = COALESCE(p_mock_location, false),
      velocidade_saida_ms           = p_velocidade_ms,
      altitude_saida_metros         = p_altitude_metros,
      timestamp_saida_cliente       = COALESCE(p_timestamp_cliente, now()),
      timestamp_saida_servidor      = now(),
      updated_by                    = v_uid
  WHERE id = p_frequencia_id;

  RETURN p_frequencia_id;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.fn_registrar_checkout(uuid, boolean, numeric, numeric, numeric, numeric, boolean, numeric, numeric, timestamptz) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.fn_registrar_checkout(uuid, boolean, numeric, numeric, numeric, numeric, boolean, numeric, numeric, timestamptz) TO authenticated, service_role;
