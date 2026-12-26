-- SCI · Pacote 09
-- 1) Não deixar um turno com aluno alocado ficar sem nenhum dia/horário (nem ser removido/desativado).
-- 2) Aviso de 6 h / escalonamento / 8 h sem check-out: dia contado em America/Fortaleza
--    (antes CURRENT_DATE em UTC: o turno da Noite nunca recebia aviso) e só dentro do prazo de saída.

begin;

-- 1a) Alocações vigentes de um turno (data de Fortaleza).
create or replace function public.fn_turno_tem_alocacao_vigente(p_turno_id uuid)
returns boolean
language sql
stable
security definer
set search_path to 'public'
as $function$
  select exists (
    select 1 from public.alocacoes_alunos al
    where al.turno_id = p_turno_id
      and al.deleted_at is null
      and (al.data_fim is null or al.data_fim >= (now() at time zone 'America/Fortaleza')::date)
  );
$function$;

revoke all on function public.fn_turno_tem_alocacao_vigente(uuid) from public, anon, authenticated;

-- 1b) turnos_horarios: tirar o último dia vigente de um turno com aluno alocado é recusado.
create or replace function public.fn_valida_ultimo_horario_turno()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
declare
  v_turno uuid;
  v_id    uuid;
begin
  if tg_op = 'DELETE' then
    v_turno := old.turno_id; v_id := old.id;
  elsif old.deleted_at is null and new.deleted_at is not null then
    v_turno := old.turno_id; v_id := old.id;
  elsif old.deleted_at is null and new.turno_id is distinct from old.turno_id then
    v_turno := old.turno_id; v_id := old.id;
  else
    return case when tg_op = 'DELETE' then old else new end;
  end if;

  if public.fn_turno_tem_alocacao_vigente(v_turno)
     and not exists (
       select 1 from public.turnos_horarios th
       where th.turno_id = v_turno and th.deleted_at is null and th.id <> v_id
     )
  then
    raise exception 'SCI: este turno tem alunos alocados e precisa de pelo menos um dia com horário. Desaloque ou realoque os alunos antes.'
      using errcode = 'P0001';
  end if;

  return case when tg_op = 'DELETE' then old else new end;
end;
$function$;

revoke all on function public.fn_valida_ultimo_horario_turno() from public, anon, authenticated;

drop trigger if exists trg_valida_ultimo_horario_turno on public.turnos_horarios;
create trigger trg_valida_ultimo_horario_turno
  before update of deleted_at, turno_id or delete on public.turnos_horarios
  for each row execute function public.fn_valida_ultimo_horario_turno();

-- 1c) turnos: remover ou desativar turno com aluno alocado é recusado.
create or replace function public.fn_valida_remocao_turno()
returns trigger
language plpgsql
set search_path to 'public'
as $function$
begin
  if (tg_op = 'DELETE')
     or (old.deleted_at is null and new.deleted_at is not null)
     or (old.ativo = true and new.ativo = false)
  then
    if public.fn_turno_tem_alocacao_vigente(old.id) then
      raise exception 'SCI: este turno tem alunos alocados. Desaloque ou realoque os alunos antes de remover o turno.'
        using errcode = 'P0001';
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end;
$function$;

revoke all on function public.fn_valida_remocao_turno() from public, anon, authenticated;

drop trigger if exists trg_valida_remocao_turno on public.turnos;
create trigger trg_valida_remocao_turno
  before update of deleted_at, ativo or delete on public.turnos
  for each row execute function public.fn_valida_remocao_turno();

-- 2) Alertas de check-out (mesma lógica do job, com data de Fortaleza e prazo de saída).
create or replace function public.fn_alertas_banco_horas()
returns void
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_hoje date := (now() at time zone 'America/Fortaleza')::date;
begin
  -- Aviso ao aluno após a carga diária.
  with elegiveis_6h as (
    update public.frequencias f
    set alerta_6h_enviado_em = now()
    from public.configuracoes c
    where c.chave = 'carga_horaria_diaria_horas' and c.deleted_at is null
      and f.data_registro >= v_hoje - 1
      and f.timestamp_saida_servidor is null
      and f.alerta_6h_enviado_em is null
      and f.deleted_at is null
      and f.status in ('pendente_validacao'::status_frequencia_enum, 'validado'::status_frequencia_enum)
      and now() >= f.timestamp_servidor + (c.valor || ' hours')::interval
      and now() <= public.fn_prazo_checkout(f.id)
    returning f.id, f.aluno_id
  )
  insert into public.notificacoes
    (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
  select aluno_id, 'checkout_pendente_6h', 'Hora de registrar sua saída',
         'Você atingiu a carga horária diária. Registre o check-out.',
         'frequencia', id, 'f0000000-0000-0000-0000-000000000000'
  from elegiveis_6h;

  -- Escalonamento ao professor 15 min depois (só marca quando há professor).
  with candidatos as (
    select f.id, f.alocacao_id
    from public.frequencias f
    where f.data_registro >= v_hoje - 1
      and f.timestamp_saida_servidor is null
      and f.alerta_6h_enviado_em is not null
      and f.escalonamento_enviado_em is null
      and f.deleted_at is null
      and f.status in ('pendente_validacao'::status_frequencia_enum, 'validado'::status_frequencia_enum)
      and now() >= f.alerta_6h_enviado_em + interval '15 minutes'
      and now() <= public.fn_prazo_checkout(f.id)
  ),
  com_destinatario as (
    select distinct c.id as frequencia_id, pt.professor_id
    from candidatos c
    join public.alocacoes_alunos al on al.id = c.alocacao_id
    join public.professor_turmas pt
      on pt.campo_id = al.campo_id and pt.deleted_at is null
     and pt.data_inicio <= v_hoje
     and (pt.data_fim is null or pt.data_fim >= v_hoje)
  ),
  marcados as (
    update public.frequencias f
    set escalonamento_enviado_em = now()
    where f.id in (select distinct frequencia_id from com_destinatario)
    returning f.id
  )
  insert into public.notificacoes
    (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
  select professor_id, 'checkout_escalonado',
         'Aluno sem check-out há mais de 15 min',
         'Aluno sob sua supervisão não registrou saída 15 minutos após o alerta de carga horária.',
         'frequencia', frequencia_id, 'f0000000-0000-0000-0000-000000000000'
  from com_destinatario
  where frequencia_id in (select id from marcados);

  -- Carga máxima (diária + extra): professor do campo e coordenação.
  with elegiveis_8h as (
    update public.frequencias f
    set alerta_8h_enviado_em = now()
    from public.configuracoes cd, public.configuracoes ce
    where cd.chave = 'carga_horaria_diaria_horas'    and cd.deleted_at is null
      and ce.chave = 'carga_horaria_extra_max_horas' and ce.deleted_at is null
      and f.data_registro >= v_hoje - 1
      and f.timestamp_saida_servidor is null
      and f.alerta_8h_enviado_em is null
      and f.deleted_at is null
      and f.status in ('pendente_validacao'::status_frequencia_enum, 'validado'::status_frequencia_enum)
      and now() >= f.timestamp_servidor + ((cd.valor::numeric + ce.valor::numeric) || ' hours')::interval
      and now() <= public.fn_prazo_checkout(f.id)
    returning f.id, f.alocacao_id
  )
  insert into public.notificacoes
    (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
  select destinos.dest, 'carga_maxima_atingida',
         'Aluno atingiu carga horária máxima (8h)',
         'Aluno sob supervisão atingiu carga diária + extra sem registrar check-out.',
         'frequencia', e.id, 'f0000000-0000-0000-0000-000000000000'
  from elegiveis_8h e
  join public.alocacoes_alunos al on al.id = e.alocacao_id
  cross join lateral (
    select pt.professor_id as dest
    from public.professor_turmas pt
    where pt.campo_id = al.campo_id and pt.deleted_at is null
      and pt.data_inicio <= v_hoje
      and (pt.data_fim is null or pt.data_fim >= v_hoje)
    union
    select u.id as dest
    from public.usuarios u
    where u.perfil = 'coordenacao' and u.ativo = true and u.deleted_at is null
  ) destinos;
end;
$function$;

revoke all on function public.fn_alertas_banco_horas() from public, anon, authenticated;

select cron.alter_job(
  (select jobid from cron.job where jobname = 'sci-alertas-banco-horas'),
  command := 'select public.fn_alertas_banco_horas();'
);

commit;
