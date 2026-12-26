-- SCI · Pacote 08
-- 1) Alocação só em turno que tem horário cadastrado (sem horário o check-in é impossível).
-- 2) Check-out do turno que atravessa a meia-noite: aceito até o fim do turno no dia seguinte
--    + a extra máxima configurada (carga_horaria_extra_max_horas). Demais turnos: até 23:59 do dia, como antes.

begin;

-- 1) Guarda no banco: turno ativo, do campo, com pelo menos um dia/horário vigente.
create or replace function public.fn_valida_turno_com_horario()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  if new.deleted_at is null then
    if not exists (
      select 1
      from public.turnos t
      join public.turnos_horarios th on th.turno_id = t.id and th.deleted_at is null
      where t.id = new.turno_id
        and t.ativo = true
        and t.deleted_at is null
    ) then
      raise exception 'SCI: este turno não tem dias e horários cadastrados no campo. Cadastre os horários do turno antes de alocar.'
        using errcode = 'P0001';
    end if;
  end if;
  return new;
end;
$function$;

revoke all on function public.fn_valida_turno_com_horario() from public, anon, authenticated;

drop trigger if exists trg_valida_turno_com_horario on public.alocacoes_alunos;
create trigger trg_valida_turno_com_horario
  before insert or update of turno_id, deleted_at on public.alocacoes_alunos
  for each row execute function public.fn_valida_turno_com_horario();

-- 2a) Prazo do check-out de uma frequência (uso interno das RPCs).
create or replace function public.fn_prazo_checkout(p_frequencia_id uuid)
returns timestamptz
language plpgsql
stable
security definer
set search_path to 'public'
as $function$
declare
  v_data   date;
  v_turno  uuid;
  v_atrav  boolean;
  v_fim    time;
  v_extra  numeric;
begin
  select f.data_registro, f.turno_id into v_data, v_turno
  from public.frequencias f where f.id = p_frequencia_id;

  if v_data is null then
    return null;
  end if;

  select th.atravessa_meia_noite, th.hora_fim into v_atrav, v_fim
  from public.turnos_horarios th
  where th.turno_id = v_turno
    and th.dia_semana = extract(dow from v_data)::smallint
    and th.deleted_at is null
  limit 1;

  if coalesce(v_atrav, false) then
    select coalesce(c.valor::numeric, 0) into v_extra
    from public.configuracoes c
    where c.chave = 'carga_horaria_extra_max_horas' and c.deleted_at is null;

    return (((v_data + 1) + v_fim) at time zone 'America/Fortaleza')
           + (coalesce(v_extra, 0) * interval '1 hour');
  end if;

  -- Turno no mesmo dia: até o fim do dia do registro (regra anterior).
  return ((v_data + 1)::timestamp at time zone 'America/Fortaleza');
end;
$function$;

revoke all on function public.fn_prazo_checkout(uuid) from public, anon, authenticated;

-- 2b) fn_registrar_checkout: troca a regra "só no dia do registro" pelo prazo acima.
create or replace function public.fn_registrar_checkout(p_frequencia_id uuid, p_gps_disponivel boolean, p_lat numeric DEFAULT NULL::numeric, p_lng numeric DEFAULT NULL::numeric, p_distancia_metros numeric DEFAULT NULL::numeric, p_precisao_metros numeric DEFAULT NULL::numeric, p_mock_location boolean DEFAULT false, p_velocidade_ms numeric DEFAULT NULL::numeric, p_altitude_metros numeric DEFAULT NULL::numeric, p_timestamp_cliente timestamp with time zone DEFAULT NULL::timestamp with time zone)
returns uuid
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_uid uuid := auth.uid();
  v_freq public.frequencias%rowtype;
begin
  if v_uid is null then
    raise exception 'SCI: não autenticado.' using errcode = '42501';
  end if;

  if public.auth_get_perfil() is distinct from 'aluno'::perfil_ator_enum then
    raise exception 'SCI: apenas o aluno registra o próprio check-out.' using errcode = '42501';
  end if;

  select * into v_freq
  from public.frequencias
  where id = p_frequencia_id
  for update;

  if not found or v_freq.aluno_id is distinct from v_uid or v_freq.deleted_at is not null then
    raise exception 'SCI: frequência não encontrada para este aluno.' using errcode = 'P0002';
  end if;

  if v_freq.timestamp_saida_servidor is not null then
    raise exception 'SCI: check-out já registrado para esta frequência.' using errcode = 'P0001';
  end if;

  if now() > public.fn_prazo_checkout(p_frequencia_id) then
    raise exception 'SCI: o prazo para o check-out desta presença terminou.' using errcode = 'P0001';
  end if;

  update public.frequencias
  set lat_saida                     = case when p_gps_disponivel then p_lat end,
      lng_saida                     = case when p_gps_disponivel then p_lng end,
      gps_saida_disponivel          = p_gps_disponivel,
      distancia_saida_metros        = p_distancia_metros,
      gps_saida_precisao_metros     = p_precisao_metros,
      mock_location_saida_detectado = coalesce(p_mock_location, false),
      velocidade_saida_ms           = p_velocidade_ms,
      altitude_saida_metros         = p_altitude_metros,
      timestamp_saida_cliente       = coalesce(p_timestamp_cliente, now()),
      timestamp_saida_servidor      = now(),
      updated_by                    = v_uid
  where id = p_frequencia_id;

  return p_frequencia_id;
end;
$function$;

revoke all on function public.fn_registrar_checkout(uuid, boolean, numeric, numeric, numeric, numeric, boolean, numeric, numeric, timestamptz) from public, anon;
grant execute on function public.fn_registrar_checkout(uuid, boolean, numeric, numeric, numeric, numeric, boolean, numeric, numeric, timestamptz) to authenticated;

-- 2c) Jornada aberta do aluno (inclui a da noite anterior, dentro do prazo).
create or replace function public.fn_jornada_aberta_aluno()
returns uuid
language plpgsql
stable
security definer
set search_path to 'public'
as $function$
declare
  v_uid uuid := auth.uid();
  v_id  uuid;
begin
  if v_uid is null or public.auth_get_perfil() is distinct from 'aluno'::perfil_ator_enum then
    return null;
  end if;

  select f.id into v_id
  from public.frequencias f
  where f.aluno_id = v_uid
    and f.deleted_at is null
    and f.timestamp_saida_servidor is null
    and f.status in ('pendente_validacao'::status_frequencia_enum, 'validado'::status_frequencia_enum)
    and f.data_registro >= ((now() at time zone 'America/Fortaleza')::date - 1)
    and now() <= public.fn_prazo_checkout(f.id)
  order by f.timestamp_servidor desc
  limit 1;

  return v_id;
end;
$function$;

revoke all on function public.fn_jornada_aberta_aluno() from public, anon;
grant execute on function public.fn_jornada_aberta_aluno() to authenticated;

commit;
