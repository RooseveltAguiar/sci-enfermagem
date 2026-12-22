-- Retrato dos jobs pg_cron de produção (xuviiirjqnaeioogfapp) em 2026-12-22
-- Total de jobs: 6
-- ATENÇÃO: Arquivo de referência em supabase/schema/. NÃO mover para migrations.

-- Job: sci-alerta-visitas-preventivo (0 6 * * *)
SELECT cron.schedule('sci-alerta-visitas-preventivo', '0 6 * * *', $$
    WITH fim_mes AS (
        SELECT (DATE_TRUNC('month', CURRENT_DATE) + INTERVAL '1 month' - INTERVAL '1 day')::date AS ultimo_dia
    ),
    minimo AS (
        SELECT valor::INT AS qtd FROM public.configuracoes
        WHERE chave = 'visitas_minimas_por_mes' AND deleted_at IS NULL
    )
    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    SELECT
        pt.professor_id,
        'visita_minima_pendente',
        'Visitas técnicas pendentes neste mês',
        format(
            'Faltam %s dia(s) para o fechamento do mês e você ainda não '
            'atingiu o mínimo de %s visita(s) técnica(s) no campo %s.',
            (SELECT ultimo_dia - CURRENT_DATE FROM fim_mes),
            m.qtd, ce.nome
        ),
        'campo', pt.campo_id, 'f0000000-0000-0000-0000-000000000000'
    FROM fim_mes fm
    CROSS JOIN minimo m
    JOIN public.professor_turmas pt
        ON pt.deleted_at IS NULL
       AND pt.data_inicio <= CURRENT_DATE
       AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
    JOIN public.campos_estagio ce ON ce.id = pt.campo_id
    WHERE fm.ultimo_dia - CURRENT_DATE = 5
      AND (
          SELECT COUNT(*) FROM public.visitas_tecnicas vt
          WHERE vt.professor_id = pt.professor_id
            AND vt.campo_id     = pt.campo_id
            AND vt.deleted_at   IS NULL
            AND vt.status       IN ('pendente_validacao', 'validada')
            AND DATE_TRUNC('month', vt.timestamp_servidor) = DATE_TRUNC('month', CURRENT_DATE)
      ) < m.qtd;
    $$);

-- Job: sci-alertas-banco-horas (*/5 * * * *)
SELECT cron.schedule('sci-alertas-banco-horas', '*/5 * * * *', $$
    WITH elegiveis_6h AS (
        UPDATE public.frequencias f
        SET alerta_6h_enviado_em = NOW()
        FROM public.configuracoes c
        WHERE c.chave = 'carga_horaria_diaria_horas' AND c.deleted_at IS NULL
          AND f.data_registro = CURRENT_DATE
          AND f.timestamp_saida_servidor IS NULL
          AND f.alerta_6h_enviado_em IS NULL
          AND f.deleted_at IS NULL
          AND NOW() >= f.timestamp_servidor + (c.valor || ' hours')::INTERVAL
        RETURNING f.id, f.aluno_id
    )
    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    SELECT aluno_id, 'checkout_pendente_6h', 'Hora de registrar sua saída',
           'Você atingiu a carga horária diária. Registre o check-out.',
           'frequencia', id, 'f0000000-0000-0000-0000-000000000000'
    FROM elegiveis_6h;

    -- Escalonamento: só consome a flag quando um professor_turmas
    -- de verdade for encontrado. Sem destinatário, a linha continua
    -- elegível no próximo ciclo (5 min) em vez de desistir para
    -- sempre — achado real durante teste: campo sem vínculo de
    -- professor consumia a flag e nunca notificava ninguém.
    WITH candidatos AS (
        SELECT f.id, f.alocacao_id
        FROM public.frequencias f
        WHERE f.data_registro = CURRENT_DATE
          AND f.timestamp_saida_servidor IS NULL
          AND f.alerta_6h_enviado_em IS NOT NULL
          AND f.escalonamento_enviado_em IS NULL
          AND f.deleted_at IS NULL
          AND NOW() >= f.alerta_6h_enviado_em + INTERVAL '15 minutes'
    ),
    com_destinatario AS (
        SELECT DISTINCT c.id AS frequencia_id, pt.professor_id
        FROM candidatos c
        JOIN public.alocacoes_alunos al ON al.id = c.alocacao_id
        JOIN public.professor_turmas pt
            ON pt.campo_id = al.campo_id AND pt.deleted_at IS NULL
           AND pt.data_inicio <= CURRENT_DATE
           AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
    ),
    marcados AS (
        UPDATE public.frequencias f
        SET escalonamento_enviado_em = NOW()
        WHERE f.id IN (SELECT DISTINCT frequencia_id FROM com_destinatario)
        RETURNING f.id
    )
    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    SELECT professor_id, 'checkout_escalonado',
           'Aluno sem check-out há mais de 15 min',
           'Aluno sob sua supervisão não registrou saída 15 minutos '
           'após o alerta de carga horária.',
           'frequencia', frequencia_id, 'f0000000-0000-0000-0000-000000000000'
    FROM com_destinatario
    WHERE frequencia_id IN (SELECT id FROM marcados);

    WITH elegiveis_8h AS (
        UPDATE public.frequencias f
        SET alerta_8h_enviado_em = NOW()
        FROM public.configuracoes cd, public.configuracoes ce
        WHERE cd.chave = 'carga_horaria_diaria_horas'    AND cd.deleted_at IS NULL
          AND ce.chave = 'carga_horaria_extra_max_horas' AND ce.deleted_at IS NULL
          AND f.data_registro = CURRENT_DATE
          AND f.timestamp_saida_servidor IS NULL
          AND f.alerta_8h_enviado_em IS NULL
          AND f.deleted_at IS NULL
          AND NOW() >= f.timestamp_servidor
                        + ((cd.valor::NUMERIC + ce.valor::NUMERIC) || ' hours')::INTERVAL
        RETURNING f.id, f.alocacao_id
    )
    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    SELECT destinos.dest, 'carga_maxima_atingida',
           'Aluno atingiu carga horária máxima (8h)',
           'Aluno sob supervisão atingiu carga diária + extra sem '
           'registrar check-out.',
           'frequencia', e.id, 'f0000000-0000-0000-0000-000000000000'
    FROM elegiveis_8h e
    JOIN public.alocacoes_alunos al ON al.id = e.alocacao_id
    CROSS JOIN LATERAL (
        SELECT pt.professor_id AS dest
        FROM public.professor_turmas pt
        WHERE pt.campo_id = al.campo_id AND pt.deleted_at IS NULL
          AND pt.data_inicio <= CURRENT_DATE
          AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
        UNION
        SELECT u.id AS dest
        FROM public.usuarios u
        WHERE u.perfil = 'coordenacao' AND u.ativo = true AND u.deleted_at IS NULL
    ) destinos;
    $$);

-- Job: sci-deteccao-falta-completa (0 5 * * *)
SELECT cron.schedule('sci-deteccao-falta-completa', '0 5 * * *', $$
    INSERT INTO public.frequencias (
        aluno_id, alocacao_id, turno_id, data_registro,
        timestamp_servidor, gps_disponivel, status, created_by
    )
    SELECT
        al.aluno_id, al.id, al.turno_id, (CURRENT_DATE - 1),
        (((CURRENT_DATE - 1)::text || ' ' || th.hora_inicio::text)::timestamp
            AT TIME ZONE 'America/Fortaleza'),
        false, 'ausente'::status_frequencia_enum,
        'f0000000-0000-0000-0000-000000000000'
    FROM public.alocacoes_alunos al
    JOIN public.turnos t
        ON t.id = al.turno_id AND t.deleted_at IS NULL AND t.ativo = true
    JOIN public.turnos_horarios th
        ON th.turno_id = t.id
       AND th.dia_semana = EXTRACT(DOW FROM (CURRENT_DATE - 1))::SMALLINT
       AND th.deleted_at IS NULL
    WHERE al.deleted_at IS NULL
      AND al.data_inicio <= (CURRENT_DATE - 1)
      AND (al.data_fim IS NULL OR al.data_fim >= (CURRENT_DATE - 1))
      AND NOT EXISTS (
          SELECT 1 FROM public.frequencias f
          WHERE f.aluno_id     = al.aluno_id
            AND f.alocacao_id  = al.id
            AND f.data_registro = (CURRENT_DATE - 1)
            AND f.deleted_at   IS NULL
      );
    $$);

-- Job: sci-escalonamento-visitas (0 6 1 * *)
SELECT cron.schedule('sci-escalonamento-visitas', '0 6 1 * *', $$
    WITH minimo AS (
        SELECT valor::INT AS qtd FROM public.configuracoes
        WHERE chave = 'visitas_minimas_por_mes' AND deleted_at IS NULL
    ),
    pendencias AS (
        SELECT pt.professor_id, pt.campo_id, up.nome AS professor_nome, ce.nome AS campo_nome
        FROM public.professor_turmas pt
        JOIN public.usuarios up ON up.id = pt.professor_id
        JOIN public.campos_estagio ce ON ce.id = pt.campo_id
        CROSS JOIN minimo m
        WHERE pt.deleted_at IS NULL
          AND pt.data_inicio <= (CURRENT_DATE - 1)
          AND (pt.data_fim IS NULL OR pt.data_fim >= (CURRENT_DATE - 1))
          AND (
              SELECT COUNT(*) FROM public.visitas_tecnicas vt
              WHERE vt.professor_id = pt.professor_id
                AND vt.campo_id     = pt.campo_id
                AND vt.deleted_at   IS NULL
                AND vt.status       IN ('pendente_validacao', 'validada')
                AND DATE_TRUNC('month', vt.timestamp_servidor) = DATE_TRUNC('month', CURRENT_DATE - 1)
          ) < m.qtd
    )
    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    SELECT
        u.id, 'visita_minima_nao_cumprida',
        'Professor não cumpriu mínimo de visitas técnicas',
        format(
            'Professor %s não atingiu o mínimo de visitas no campo %s '
            'no mês encerrado. Sem tolerância — mês fechado.',
            p.professor_nome, p.campo_nome
        ),
        'campo', p.campo_id, 'f0000000-0000-0000-0000-000000000000'
    FROM pendencias p
    CROSS JOIN public.usuarios u
    WHERE u.perfil = 'coordenacao' AND u.ativo = true AND u.deleted_at IS NULL;
    $$);

-- Job: sci-retencao-gps-fase2 (0 6 * * *)
SELECT cron.schedule('sci-retencao-gps-fase2', '0 6 * * *', $$
    UPDATE public.frequencias
    SET
        lat_registro                = ROUND(lat_registro::NUMERIC, 2),
        lng_registro                = ROUND(lng_registro::NUMERIC, 2),
        coordenadas_anonimizadas_em = NOW()
    WHERE
        lat_registro                IS NOT NULL
        AND coordenadas_anonimizadas_em IS NULL
        AND timestamp_servidor      < NOW() - INTERVAL '90 days';
    $$);

-- Job: sci-retencao-gps-fase3 (5 6 * * *)
SELECT cron.schedule('sci-retencao-gps-fase3', '5 6 * * *', $$
    UPDATE public.frequencias
    SET
        lat_registro        = NULL,
        lng_registro         = NULL,
        gps_precisao_metros  = NULL,
        altitude_metros      = NULL,
        velocidade_ms        = NULL,
        distancia_metros     = NULL,
        gps_disponivel       = false
    WHERE
        timestamp_servidor   < NOW() - INTERVAL '365 days'
        AND lat_registro     IS NOT NULL;
    $$);
