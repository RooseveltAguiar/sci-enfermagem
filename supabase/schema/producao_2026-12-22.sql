-- =============================================================================
-- Retrato estrutural do schema public — Projeto Supabase: xuviiirjqnaeioogfapp
-- Data: 2026-12-22
-- Gerado via pg_catalog (sem dados; exclui objetos pertencentes a extensões).
-- ATENÇÃO: Arquivo de referência em supabase/schema/. NÃO mover para migrations.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- EXTENSÕES (7)
-- -----------------------------------------------------------------------------
CREATE EXTENSION IF NOT EXISTS "pg_cron" WITH SCHEMA "pg_catalog"; -- v1.6.4
CREATE EXTENSION IF NOT EXISTS "pg_stat_statements" WITH SCHEMA "extensions"; -- v1.11
CREATE EXTENSION IF NOT EXISTS "pgcrypto" WITH SCHEMA "extensions"; -- v1.3
CREATE EXTENSION IF NOT EXISTS "plpgsql" WITH SCHEMA "pg_catalog"; -- v1.0
CREATE EXTENSION IF NOT EXISTS "postgis" WITH SCHEMA "public"; -- v3.3.7
CREATE EXTENSION IF NOT EXISTS "supabase_vault" WITH SCHEMA "vault"; -- v0.3.1
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA "extensions"; -- v1.1

-- -----------------------------------------------------------------------------
-- TIPOS CUSTOMIZADOS (9)
-- -----------------------------------------------------------------------------
CREATE TYPE public."decisao_ratificacao_enum" AS ENUM (
    'ratificado',
    'recusado'
);

CREATE TYPE public."etapa_rejeicao_enum" AS ENUM (
    'validacao',
    'ratificacao'
);

CREATE TYPE public."perfil_ator_enum" AS ENUM (
    'aluno',
    'supervisor',
    'professor',
    'coordenacao'
);

CREATE TYPE public."status_atividade_enum" AS ENUM (
    'pendente_validacao',
    'validado',
    'rejeitado'
);

CREATE TYPE public."status_avaliacao_enum" AS ENUM (
    'rascunho',
    'submetida',
    'validada',
    'aprovada'
);

CREATE TYPE public."status_frequencia_enum" AS ENUM (
    'pendente_validacao',
    'validado',
    'rejeitado',
    'ausente',
    'abonado_pend_ratificacao',
    'ratificado'
);

CREATE TYPE public."status_visita_enum" AS ENUM (
    'pendente_validacao',
    'validada',
    'rejeitada'
);

CREATE TYPE public."tipo_avaliacao_enum" AS ENUM (
    'setorial',
    'do_interno',
    'autoavaliacao'
);

CREATE TYPE public."tipo_turno_enum" AS ENUM (
    'manha',
    'tarde',
    'noite'
);

-- -----------------------------------------------------------------------------
-- TABELAS (32)
-- -----------------------------------------------------------------------------
CREATE TABLE public."abonos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "frequencia_id" uuid NOT NULL,
    "abonado_por" uuid NOT NULL,
    "justificativa" text NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "abonos_justificativa_check" CHECK ((length(TRIM(BOTH FROM justificativa)) >= 50)),
    CONSTRAINT "chk_abonos_justificativa_length" CHECK ((length(justificativa) <= 2000)),
    CONSTRAINT "abonos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."alocacoes_alunos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "aluno_id" uuid NOT NULL,
    "campo_id" uuid NOT NULL,
    "turno_id" uuid NOT NULL,
    "data_inicio" date NOT NULL,
    "data_fim" date,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "alocacoes_alunos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."atividades" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "aluno_id" uuid NOT NULL,
    "alocacao_id" uuid NOT NULL,
    "tipo" character varying(10) NOT NULL,
    "lista_atividade_id" uuid,
    "descricao_outra" text,
    "data_registro" date NOT NULL,
    "status" status_atividade_enum DEFAULT 'pendente_validacao'::status_atividade_enum NOT NULL,
    "validado_por" uuid,
    "validado_em" timestamp with time zone,
    "justificativa_rejeicao" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "atividades_tipo_check" CHECK (((tipo)::text = ANY ((ARRAY['padrao'::character varying, 'outra'::character varying])::text[]))),
    CONSTRAINT "chk_justificativa_rejeicao" CHECK (((status <> 'rejeitado'::status_atividade_enum) OR (length(TRIM(BOTH FROM COALESCE(justificativa_rejeicao, ''::text))) >= 20))),
    CONSTRAINT "chk_tipo_outra_exige_descricao" CHECK ((((tipo)::text <> 'outra'::text) OR (length(TRIM(BOTH FROM COALESCE(descricao_outra, ''::text))) >= 10))),
    CONSTRAINT "chk_tipo_padrao_exige_id" CHECK ((((tipo)::text <> 'padrao'::text) OR (lista_atividade_id IS NOT NULL))),
    CONSTRAINT "atividades_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."avaliacoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "alocacao_id" uuid NOT NULL,
    "aluno_id" uuid NOT NULL,
    "avaliador_id" uuid NOT NULL,
    "tipo" tipo_avaliacao_enum NOT NULL,
    "periodo_referencia" date NOT NULL,
    "status" status_avaliacao_enum DEFAULT 'rascunho'::status_avaliacao_enum NOT NULL,
    "nota_geral" smallint,
    "pontos_positivos" text,
    "pontos_melhoria" text,
    "comentario_livre" text,
    "comentario_validacao" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_avaliacoes_pontos_length" CHECK (((length(pontos_positivos) <= 3000) AND (length(pontos_melhoria) <= 3000) AND (length(comentario_livre) <= 3000))),
    CONSTRAINT "chk_comentario_validacao_min" CHECK (((comentario_validacao IS NULL) OR (length(TRIM(BOTH FROM comentario_validacao)) >= 20))),
    CONSTRAINT "chk_nota_geral" CHECK (((nota_geral IS NULL) OR ((nota_geral >= 1) AND (nota_geral <= 10)))),
    CONSTRAINT "chk_periodo_primeiro_dia" CHECK ((EXTRACT(day FROM periodo_referencia) = (1)::numeric)),
    CONSTRAINT "chk_pontos_melhoria_min" CHECK (((pontos_melhoria IS NULL) OR (length(TRIM(BOTH FROM pontos_melhoria)) >= 20))),
    CONSTRAINT "chk_pontos_positivos_min" CHECK (((pontos_positivos IS NULL) OR (length(TRIM(BOTH FROM pontos_positivos)) >= 20))),
    CONSTRAINT "avaliacoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."avaliacoes_historico_status" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "avaliacao_id" uuid NOT NULL,
    "status_anterior" status_avaliacao_enum,
    "status_novo" status_avaliacao_enum NOT NULL,
    "alterado_por" uuid NOT NULL,
    "alterado_em" timestamp with time zone DEFAULT now() NOT NULL,
    "referencia_tipo" character varying(50),
    CONSTRAINT "avaliacoes_historico_status_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."avaliacoes_transicoes_permitidas" (
    "status_atual" status_avaliacao_enum NOT NULL,
    "status_proximo" status_avaliacao_enum NOT NULL,
    CONSTRAINT "avaliacoes_transicoes_permitidas_pkey" PRIMARY KEY (status_atual, status_proximo)
);

CREATE TABLE public."banco_horas_aluno" (
    "aluno_id" uuid NOT NULL,
    "saldo_horas" numeric(6,2) DEFAULT 0 NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_by" uuid,
    CONSTRAINT "banco_horas_aluno_saldo_horas_check" CHECK ((saldo_horas <= (0)::numeric)),
    CONSTRAINT "banco_horas_aluno_pkey" PRIMARY KEY (aluno_id)
);

CREATE TABLE public."banco_horas_lancamentos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "aluno_id" uuid NOT NULL,
    "frequencia_id" uuid,
    "tipo" character varying(30) NOT NULL,
    "horas" numeric(5,2) NOT NULL,
    "saldo_resultante" numeric(6,2) NOT NULL,
    "data_referencia" date NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    CONSTRAINT "banco_horas_lancamentos_horas_check" CHECK ((horas > (0)::numeric)),
    CONSTRAINT "banco_horas_lancamentos_tipo_check" CHECK (((tipo)::text = ANY ((ARRAY['debito_falta_completa'::character varying, 'debito_saida_antecipada'::character varying, 'credito_abatimento'::character varying])::text[]))),
    CONSTRAINT "banco_horas_lancamentos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."campos_estagio" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "nome" character varying(255) NOT NULL,
    "endereco" text NOT NULL,
    "latitude" numeric(9,6) NOT NULL,
    "longitude" numeric(9,6) NOT NULL,
    "raio_metros" integer NOT NULL,
    "geom" geography(Point,4326),
    "ativo" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "campos_estagio_latitude_check" CHECK (((latitude >= ('-90'::integer)::numeric) AND (latitude <= (90)::numeric))),
    CONSTRAINT "campos_estagio_longitude_check" CHECK (((longitude >= ('-180'::integer)::numeric) AND (longitude <= (180)::numeric))),
    CONSTRAINT "campos_estagio_raio_metros_check" CHECK ((raio_metros > 0)),
    CONSTRAINT "campos_estagio_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."comentarios_atividade" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "atividade_id" uuid NOT NULL,
    "autor_id" uuid NOT NULL,
    "texto" text NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "comentarios_atividade_texto_check" CHECK ((length(TRIM(BOTH FROM texto)) > 0)),
    CONSTRAINT "comentarios_atividade_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."configuracoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "chave" character varying(100) NOT NULL,
    "valor" text NOT NULL,
    "descricao" text,
    "escopo_id" uuid,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "configuracoes_pkey" PRIMARY KEY (id),
    CONSTRAINT "configuracoes_chave_key" UNIQUE (chave)
);

CREATE TABLE public."conflitos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "aluno_id" uuid NOT NULL,
    "campo_id" uuid NOT NULL,
    "descricao" text NOT NULL,
    "data_fato" date NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_conflitos_descricao_length" CHECK ((length(descricao) <= 5000)),
    CONSTRAINT "conflitos_descricao_check" CHECK ((length(TRIM(BOTH FROM descricao)) >= 20)),
    CONSTRAINT "conflitos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."conversas" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "participante_1_id" uuid NOT NULL,
    "participante_2_id" uuid NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    CONSTRAINT "chk_conversas_participantes_diferentes" CHECK ((participante_1_id <> participante_2_id)),
    CONSTRAINT "chk_conversas_participantes_ordenados" CHECK ((participante_1_id < participante_2_id)),
    CONSTRAINT "conversas_pkey" PRIMARY KEY (id),
    CONSTRAINT "uq_conversas_par" UNIQUE (participante_1_id, participante_2_id)
);

CREATE TABLE public."documentos_abono" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "abono_id" uuid NOT NULL,
    "nome_arquivo" character varying(255) NOT NULL,
    "caminho_referencia" text NOT NULL,
    "mime_type" character varying(127) NOT NULL,
    "tamanho_bytes" integer NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "documentos_abono_mime_type_check" CHECK (((mime_type)::text = ANY ((ARRAY['application/pdf'::character varying, 'image/jpeg'::character varying, 'image/png'::character varying])::text[]))),
    CONSTRAINT "documentos_abono_tamanho_bytes_check" CHECK (((tamanho_bytes > 0) AND (tamanho_bytes <= 5242880))),
    CONSTRAINT "documentos_abono_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."frequencias" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "aluno_id" uuid NOT NULL,
    "alocacao_id" uuid NOT NULL,
    "turno_id" uuid NOT NULL,
    "data_registro" date NOT NULL,
    "timestamp_servidor" timestamp with time zone NOT NULL,
    "timestamp_cliente" timestamp with time zone,
    "sincronizado_em" timestamp with time zone,
    "origem_offline" boolean DEFAULT false NOT NULL,
    "lat_registro" numeric(9,6),
    "lng_registro" numeric(9,6),
    "gps_disponivel" boolean DEFAULT true NOT NULL,
    "gps_precisao_metros" numeric(8,2),
    "distancia_metros" numeric(8,2),
    "status" status_frequencia_enum DEFAULT 'pendente_validacao'::status_frequencia_enum NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    "mock_location_detectado" boolean DEFAULT false NOT NULL,
    "velocidade_ms" numeric(8,3),
    "altitude_metros" numeric(8,2),
    "nivel_confianca_gps" smallint DEFAULT 2 NOT NULL,
    "motivo_rejeicao_sync" character varying(100),
    "coordenadas_anonimizadas_em" timestamp with time zone,
    "timestamp_saida_servidor" timestamp with time zone,
    "timestamp_saida_cliente" timestamp with time zone,
    "lat_saida" numeric(9,6),
    "lng_saida" numeric(9,6),
    "gps_saida_disponivel" boolean,
    "gps_saida_precisao_metros" numeric(8,2),
    "distancia_saida_metros" numeric(8,2),
    "nivel_confianca_gps_saida" smallint,
    "mock_location_saida_detectado" boolean DEFAULT false NOT NULL,
    "velocidade_saida_ms" numeric(8,3),
    "altitude_saida_metros" numeric(8,2),
    "alerta_6h_enviado_em" timestamp with time zone,
    "alerta_8h_enviado_em" timestamp with time zone,
    "escalonamento_enviado_em" timestamp with time zone,
    "horas_trabalhadas" numeric(5,2) GENERATED ALWAYS AS (
CASE
    WHEN (timestamp_saida_servidor IS NOT NULL) THEN round((EXTRACT(epoch FROM (timestamp_saida_servidor - timestamp_servidor)) / 3600.0), 2)
    ELSE NULL::numeric
END) STORED,
    CONSTRAINT "chk_gps_coords" CHECK ((((gps_disponivel = true) AND (lat_registro IS NOT NULL) AND (lng_registro IS NOT NULL)) OR ((gps_disponivel = false) AND (lat_registro IS NULL) AND (lng_registro IS NULL)))),
    CONSTRAINT "chk_gps_saida_coords" CHECK (((gps_saida_disponivel IS NOT TRUE) OR ((lat_saida IS NOT NULL) AND (lng_saida IS NOT NULL)))),
    CONSTRAINT "chk_nivel_confianca" CHECK (((nivel_confianca_gps >= 0) AND (nivel_confianca_gps <= 3))),
    CONSTRAINT "chk_saida_apos_entrada" CHECK (((timestamp_saida_servidor IS NULL) OR (timestamp_saida_servidor > timestamp_servidor))),
    CONSTRAINT "frequencias_nivel_confianca_gps_saida_check" CHECK (((nivel_confianca_gps_saida >= 0) AND (nivel_confianca_gps_saida <= 3))),
    CONSTRAINT "frequencias_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."frequencias_historico_status" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "frequencia_id" uuid NOT NULL,
    "status_anterior" status_frequencia_enum,
    "status_novo" status_frequencia_enum NOT NULL,
    "alterado_por" uuid NOT NULL,
    "alterado_em" timestamp with time zone DEFAULT now() NOT NULL,
    "referencia_tipo" character varying(50),
    "referencia_id" uuid,
    CONSTRAINT "frequencias_historico_status_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."legislacoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "titulo" character varying(255) NOT NULL,
    "corpo" text,
    "referencia_documento" text,
    "tipo" character varying(50) NOT NULL,
    "vigencia_inicio" date,
    "vigencia_fim" date,
    "ativo" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_legislacao_conteudo" CHECK (((corpo IS NOT NULL) OR (referencia_documento IS NOT NULL))),
    CONSTRAINT "legislacoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."lista_atividades_padrao" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "nome" character varying(255) NOT NULL,
    "descricao" text,
    "ativo" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "lista_atividades_padrao_pkey" PRIMARY KEY (id),
    CONSTRAINT "lista_atividades_padrao_nome_key" UNIQUE (nome)
);

CREATE TABLE public."mensagens" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "conversa_id" uuid NOT NULL,
    "remetente_id" uuid NOT NULL,
    "conteudo" text NOT NULL,
    "lida" boolean DEFAULT false NOT NULL,
    "lida_em" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_by" uuid,
    CONSTRAINT "mensagens_conteudo_check" CHECK (((length(TRIM(BOTH FROM conteudo)) > 0) AND (length(conteudo) <= 5000))),
    CONSTRAINT "mensagens_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."notificacoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "destinatario_id" uuid NOT NULL,
    "tipo" character varying(100) NOT NULL,
    "titulo" character varying(255) NOT NULL,
    "corpo" text NOT NULL,
    "referencia_tipo" character varying(50),
    "referencia_id" uuid,
    "lida" boolean DEFAULT false NOT NULL,
    "lida_em" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "notificacoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."professor_turmas" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "professor_id" uuid NOT NULL,
    "campo_id" uuid NOT NULL,
    "data_inicio" date NOT NULL,
    "data_fim" date,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "professor_turmas_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."ratificacoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "frequencia_id" uuid NOT NULL,
    "ratificado_por" uuid NOT NULL,
    "decisao" decisao_ratificacao_enum NOT NULL,
    "justificativa" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_justificativa_recusa" CHECK (((decisao = 'ratificado'::decisao_ratificacao_enum) OR ((decisao = 'recusado'::decisao_ratificacao_enum) AND (length(TRIM(BOTH FROM COALESCE(justificativa, ''::text))) >= 20)))),
    CONSTRAINT "ratificacoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."rejeicoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "frequencia_id" uuid NOT NULL,
    "rejeitado_por" uuid NOT NULL,
    "etapa" etapa_rejeicao_enum NOT NULL,
    "justificativa" text NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "rejeicoes_justificativa_check" CHECK ((length(TRIM(BOTH FROM justificativa)) >= 20)),
    CONSTRAINT "rejeicoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."sessoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "usuario_id" uuid NOT NULL,
    "token_hash" character varying(255) NOT NULL,
    "criado_em" timestamp with time zone DEFAULT now() NOT NULL,
    "expira_em" timestamp with time zone NOT NULL,
    "revogada" boolean DEFAULT false NOT NULL,
    "revogada_em" timestamp with time zone,
    "ip_origem" inet,
    "user_agent" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    CONSTRAINT "sessoes_pkey" PRIMARY KEY (id),
    CONSTRAINT "sessoes_token_hash_key" UNIQUE (token_hash)
);

CREATE TABLE public."sugestoes" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "autor_id" uuid NOT NULL,
    "texto" text NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_sugestoes_texto_length" CHECK ((length(texto) <= 5000)),
    CONSTRAINT "sugestoes_texto_check" CHECK ((length(TRIM(BOTH FROM texto)) > 0)),
    CONSTRAINT "sugestoes_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."supervisor_campos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "supervisor_id" uuid NOT NULL,
    "campo_id" uuid NOT NULL,
    "data_inicio" date NOT NULL,
    "data_fim" date,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "supervisor_campos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."termos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "titulo" character varying(255) NOT NULL,
    "conteudo" text NOT NULL,
    "versao" character varying(20) NOT NULL,
    "data_inicio_vigencia" date NOT NULL,
    "ativo" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "termos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."transicoes_status_permitidas" (
    "status_atual" status_frequencia_enum NOT NULL,
    "status_proximo" status_frequencia_enum NOT NULL,
    CONSTRAINT "transicoes_status_permitidas_pkey" PRIMARY KEY (status_atual, status_proximo)
);

CREATE TABLE public."turnos" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "campo_id" uuid NOT NULL,
    "tipo" tipo_turno_enum NOT NULL,
    "ativo" boolean DEFAULT true NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid NOT NULL,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "turnos_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."turnos_horarios" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "turno_id" uuid NOT NULL,
    "dia_semana" smallint NOT NULL,
    "hora_inicio" time without time zone NOT NULL,
    "hora_fim" time without time zone NOT NULL,
    "atravessa_meia_noite" boolean DEFAULT false NOT NULL,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "turnos_horarios_dia_semana_check" CHECK (((dia_semana >= 0) AND (dia_semana <= 6))),
    CONSTRAINT "turnos_horarios_pkey" PRIMARY KEY (id)
);

CREATE TABLE public."usuarios" (
    "id" uuid NOT NULL,
    "cpf" character varying(11) NOT NULL,
    "nome" character varying(255) NOT NULL,
    "email" character varying(255),
    "perfil" perfil_ator_enum NOT NULL,
    "ativo" boolean DEFAULT true NOT NULL,
    "tentativas_login" smallint DEFAULT 0 NOT NULL,
    "bloqueado_ate" timestamp with time zone,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    "data_aceite_termos" timestamp with time zone,
    "versao_termos_aceita" character varying(20),
    CONSTRAINT "chk_cpf_valido" CHECK (fn_valida_cpf((cpf)::text)) NOT VALID,
    CONSTRAINT "usuarios_pkey" PRIMARY KEY (id),
    CONSTRAINT "usuarios_cpf_key" UNIQUE (cpf),
    CONSTRAINT "usuarios_email_key" UNIQUE (email)
);

CREATE TABLE public."visitas_tecnicas" (
    "id" uuid DEFAULT gen_random_uuid() NOT NULL,
    "professor_id" uuid NOT NULL,
    "campo_id" uuid NOT NULL,
    "relato" text NOT NULL,
    "timestamp_servidor" timestamp with time zone NOT NULL,
    "timestamp_cliente" timestamp with time zone,
    "lat" numeric(9,6),
    "lng" numeric(9,6),
    "gps_disponivel" boolean DEFAULT true NOT NULL,
    "gps_precisao_metros" numeric(8,2),
    "distancia_metros" numeric(8,2),
    "nivel_confianca_gps" smallint,
    "mock_location_detectado" boolean DEFAULT false NOT NULL,
    "velocidade_ms" numeric(8,3),
    "altitude_metros" numeric(8,2),
    "status" status_visita_enum DEFAULT 'pendente_validacao'::status_visita_enum NOT NULL,
    "validado_por" uuid,
    "validado_em" timestamp with time zone,
    "justificativa_rejeicao" text,
    "created_at" timestamp with time zone DEFAULT now() NOT NULL,
    "updated_at" timestamp with time zone DEFAULT now() NOT NULL,
    "created_by" uuid,
    "updated_by" uuid,
    "deleted_at" timestamp with time zone,
    CONSTRAINT "chk_visita_gps_coords" CHECK (((gps_disponivel IS NOT TRUE) OR ((lat IS NOT NULL) AND (lng IS NOT NULL)))),
    CONSTRAINT "visitas_tecnicas_justificativa_rejeicao_check" CHECK (((justificativa_rejeicao IS NULL) OR (length(TRIM(BOTH FROM justificativa_rejeicao)) >= 20))),
    CONSTRAINT "visitas_tecnicas_nivel_confianca_gps_check" CHECK (((nivel_confianca_gps >= 0) AND (nivel_confianca_gps <= 3))),
    CONSTRAINT "visitas_tecnicas_relato_check" CHECK (((length(TRIM(BOTH FROM relato)) >= 30) AND (length(relato) <= 5000))),
    CONSTRAINT "visitas_tecnicas_pkey" PRIMARY KEY (id)
);

-- -----------------------------------------------------------------------------
-- FOREIGN KEYS (102)
-- -----------------------------------------------------------------------------
ALTER TABLE ONLY public."abonos" ADD CONSTRAINT "abonos_abonado_por_fkey" FOREIGN KEY (abonado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."abonos" ADD CONSTRAINT "abonos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."abonos" ADD CONSTRAINT "abonos_frequencia_id_fkey" FOREIGN KEY (frequencia_id) REFERENCES frequencias(id);
ALTER TABLE ONLY public."abonos" ADD CONSTRAINT "abonos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."alocacoes_alunos" ADD CONSTRAINT "alocacoes_alunos_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."alocacoes_alunos" ADD CONSTRAINT "alocacoes_alunos_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."alocacoes_alunos" ADD CONSTRAINT "alocacoes_alunos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."alocacoes_alunos" ADD CONSTRAINT "alocacoes_alunos_turno_id_fkey" FOREIGN KEY (turno_id) REFERENCES turnos(id);
ALTER TABLE ONLY public."alocacoes_alunos" ADD CONSTRAINT "alocacoes_alunos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_alocacao_id_fkey" FOREIGN KEY (alocacao_id) REFERENCES alocacoes_alunos(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_lista_atividade_id_fkey" FOREIGN KEY (lista_atividade_id) REFERENCES lista_atividades_padrao(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."atividades" ADD CONSTRAINT "atividades_validado_por_fkey" FOREIGN KEY (validado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes" ADD CONSTRAINT "avaliacoes_alocacao_id_fkey" FOREIGN KEY (alocacao_id) REFERENCES alocacoes_alunos(id);
ALTER TABLE ONLY public."avaliacoes" ADD CONSTRAINT "avaliacoes_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes" ADD CONSTRAINT "avaliacoes_avaliador_id_fkey" FOREIGN KEY (avaliador_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes" ADD CONSTRAINT "avaliacoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes" ADD CONSTRAINT "avaliacoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes_historico_status" ADD CONSTRAINT "avaliacoes_historico_status_alterado_por_fkey" FOREIGN KEY (alterado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."avaliacoes_historico_status" ADD CONSTRAINT "avaliacoes_historico_status_avaliacao_id_fkey" FOREIGN KEY (avaliacao_id) REFERENCES avaliacoes(id);
ALTER TABLE ONLY public."banco_horas_aluno" ADD CONSTRAINT "banco_horas_aluno_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."banco_horas_aluno" ADD CONSTRAINT "banco_horas_aluno_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."banco_horas_lancamentos" ADD CONSTRAINT "banco_horas_lancamentos_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."banco_horas_lancamentos" ADD CONSTRAINT "banco_horas_lancamentos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."banco_horas_lancamentos" ADD CONSTRAINT "banco_horas_lancamentos_frequencia_id_fkey" FOREIGN KEY (frequencia_id) REFERENCES frequencias(id);
ALTER TABLE ONLY public."campos_estagio" ADD CONSTRAINT "campos_estagio_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."campos_estagio" ADD CONSTRAINT "campos_estagio_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."comentarios_atividade" ADD CONSTRAINT "comentarios_atividade_atividade_id_fkey" FOREIGN KEY (atividade_id) REFERENCES atividades(id);
ALTER TABLE ONLY public."comentarios_atividade" ADD CONSTRAINT "comentarios_atividade_autor_id_fkey" FOREIGN KEY (autor_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."comentarios_atividade" ADD CONSTRAINT "comentarios_atividade_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."comentarios_atividade" ADD CONSTRAINT "comentarios_atividade_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."configuracoes" ADD CONSTRAINT "configuracoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."configuracoes" ADD CONSTRAINT "configuracoes_escopo_id_fkey" FOREIGN KEY (escopo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."configuracoes" ADD CONSTRAINT "configuracoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conflitos" ADD CONSTRAINT "conflitos_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conflitos" ADD CONSTRAINT "conflitos_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."conflitos" ADD CONSTRAINT "conflitos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conflitos" ADD CONSTRAINT "conflitos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conversas" ADD CONSTRAINT "conversas_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conversas" ADD CONSTRAINT "conversas_participante_1_id_fkey" FOREIGN KEY (participante_1_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conversas" ADD CONSTRAINT "conversas_participante_2_id_fkey" FOREIGN KEY (participante_2_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."conversas" ADD CONSTRAINT "conversas_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."documentos_abono" ADD CONSTRAINT "documentos_abono_abono_id_fkey" FOREIGN KEY (abono_id) REFERENCES abonos(id);
ALTER TABLE ONLY public."documentos_abono" ADD CONSTRAINT "documentos_abono_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."documentos_abono" ADD CONSTRAINT "documentos_abono_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."frequencias" ADD CONSTRAINT "frequencias_alocacao_id_fkey" FOREIGN KEY (alocacao_id) REFERENCES alocacoes_alunos(id);
ALTER TABLE ONLY public."frequencias" ADD CONSTRAINT "frequencias_aluno_id_fkey" FOREIGN KEY (aluno_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."frequencias" ADD CONSTRAINT "frequencias_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."frequencias" ADD CONSTRAINT "frequencias_turno_id_fkey" FOREIGN KEY (turno_id) REFERENCES turnos(id);
ALTER TABLE ONLY public."frequencias" ADD CONSTRAINT "frequencias_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."frequencias_historico_status" ADD CONSTRAINT "frequencias_historico_status_alterado_por_fkey" FOREIGN KEY (alterado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."frequencias_historico_status" ADD CONSTRAINT "frequencias_historico_status_frequencia_id_fkey" FOREIGN KEY (frequencia_id) REFERENCES frequencias(id);
ALTER TABLE ONLY public."legislacoes" ADD CONSTRAINT "legislacoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."legislacoes" ADD CONSTRAINT "legislacoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."lista_atividades_padrao" ADD CONSTRAINT "lista_atividades_padrao_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."lista_atividades_padrao" ADD CONSTRAINT "lista_atividades_padrao_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."mensagens" ADD CONSTRAINT "mensagens_conversa_id_fkey" FOREIGN KEY (conversa_id) REFERENCES conversas(id);
ALTER TABLE ONLY public."mensagens" ADD CONSTRAINT "mensagens_remetente_id_fkey" FOREIGN KEY (remetente_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."mensagens" ADD CONSTRAINT "mensagens_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."notificacoes" ADD CONSTRAINT "notificacoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."notificacoes" ADD CONSTRAINT "notificacoes_destinatario_id_fkey" FOREIGN KEY (destinatario_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."notificacoes" ADD CONSTRAINT "notificacoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."professor_turmas" ADD CONSTRAINT "professor_turmas_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."professor_turmas" ADD CONSTRAINT "professor_turmas_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."professor_turmas" ADD CONSTRAINT "professor_turmas_professor_id_fkey" FOREIGN KEY (professor_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."professor_turmas" ADD CONSTRAINT "professor_turmas_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."ratificacoes" ADD CONSTRAINT "ratificacoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."ratificacoes" ADD CONSTRAINT "ratificacoes_frequencia_id_fkey" FOREIGN KEY (frequencia_id) REFERENCES frequencias(id);
ALTER TABLE ONLY public."ratificacoes" ADD CONSTRAINT "ratificacoes_ratificado_por_fkey" FOREIGN KEY (ratificado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."ratificacoes" ADD CONSTRAINT "ratificacoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."rejeicoes" ADD CONSTRAINT "rejeicoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."rejeicoes" ADD CONSTRAINT "rejeicoes_frequencia_id_fkey" FOREIGN KEY (frequencia_id) REFERENCES frequencias(id);
ALTER TABLE ONLY public."rejeicoes" ADD CONSTRAINT "rejeicoes_rejeitado_por_fkey" FOREIGN KEY (rejeitado_por) REFERENCES usuarios(id);
ALTER TABLE ONLY public."rejeicoes" ADD CONSTRAINT "rejeicoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sessoes" ADD CONSTRAINT "sessoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sessoes" ADD CONSTRAINT "sessoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sessoes" ADD CONSTRAINT "sessoes_usuario_id_fkey" FOREIGN KEY (usuario_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sugestoes" ADD CONSTRAINT "sugestoes_autor_id_fkey" FOREIGN KEY (autor_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sugestoes" ADD CONSTRAINT "sugestoes_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."sugestoes" ADD CONSTRAINT "sugestoes_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."supervisor_campos" ADD CONSTRAINT "supervisor_campos_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."supervisor_campos" ADD CONSTRAINT "supervisor_campos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."supervisor_campos" ADD CONSTRAINT "supervisor_campos_supervisor_id_fkey" FOREIGN KEY (supervisor_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."supervisor_campos" ADD CONSTRAINT "supervisor_campos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."termos" ADD CONSTRAINT "termos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."termos" ADD CONSTRAINT "termos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."turnos" ADD CONSTRAINT "turnos_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."turnos" ADD CONSTRAINT "turnos_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."turnos" ADD CONSTRAINT "turnos_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."turnos_horarios" ADD CONSTRAINT "turnos_horarios_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."turnos_horarios" ADD CONSTRAINT "turnos_horarios_turno_id_fkey" FOREIGN KEY (turno_id) REFERENCES turnos(id);
ALTER TABLE ONLY public."turnos_horarios" ADD CONSTRAINT "turnos_horarios_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."usuarios" ADD CONSTRAINT "usuarios_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."usuarios" ADD CONSTRAINT "usuarios_id_fkey" FOREIGN KEY (id) REFERENCES auth.users(id);
ALTER TABLE ONLY public."usuarios" ADD CONSTRAINT "usuarios_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."visitas_tecnicas" ADD CONSTRAINT "visitas_tecnicas_campo_id_fkey" FOREIGN KEY (campo_id) REFERENCES campos_estagio(id);
ALTER TABLE ONLY public."visitas_tecnicas" ADD CONSTRAINT "visitas_tecnicas_created_by_fkey" FOREIGN KEY (created_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."visitas_tecnicas" ADD CONSTRAINT "visitas_tecnicas_professor_id_fkey" FOREIGN KEY (professor_id) REFERENCES usuarios(id);
ALTER TABLE ONLY public."visitas_tecnicas" ADD CONSTRAINT "visitas_tecnicas_updated_by_fkey" FOREIGN KEY (updated_by) REFERENCES usuarios(id);
ALTER TABLE ONLY public."visitas_tecnicas" ADD CONSTRAINT "visitas_tecnicas_validado_por_fkey" FOREIGN KEY (validado_por) REFERENCES usuarios(id);

-- -----------------------------------------------------------------------------
-- ÍNDICES (63)
-- -----------------------------------------------------------------------------
CREATE INDEX idx_abonos_frequencia ON public.abonos USING btree (frequencia_id) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_abonos_frequencia_id ON public.abonos USING btree (frequencia_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_alocacoes_aluno_periodo ON public.alocacoes_alunos USING btree (aluno_id, data_inicio, data_fim) WHERE (deleted_at IS NULL);
CREATE INDEX idx_alocacoes_campo_ativo ON public.alocacoes_alunos USING btree (campo_id) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_alocacoes_aluno_turno_data_inicio ON public.alocacoes_alunos USING btree (aluno_id, turno_id, data_inicio) WHERE (deleted_at IS NULL);
CREATE INDEX idx_atividades_alocacao_data ON public.atividades USING btree (alocacao_id, data_registro) WHERE (deleted_at IS NULL);
CREATE INDEX idx_atividades_alocacao_status ON public.atividades USING btree (alocacao_id, status) WHERE (deleted_at IS NULL);
CREATE INDEX idx_atividades_aluno_data ON public.atividades USING btree (aluno_id, data_registro DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_atividades_data_aluno ON public.atividades USING btree (data_registro, aluno_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_alocacao ON public.avaliacoes USING btree (alocacao_id, tipo) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_alocacao_periodo ON public.avaliacoes USING btree (alocacao_id, periodo_referencia) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_aluno_created ON public.avaliacoes USING btree (aluno_id, created_at DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_aluno_periodo ON public.avaliacoes USING btree (aluno_id, periodo_referencia DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_avaliador ON public.avaliacoes USING btree (avaliador_id, status) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_status ON public.avaliacoes USING btree (status) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_avaliacoes_alocacao_tipo_periodo_avaliador ON public.avaliacoes USING btree (alocacao_id, tipo, periodo_referencia, avaliador_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_avaliacoes_historico_avaliacao ON public.avaliacoes_historico_status USING btree (avaliacao_id, alterado_em DESC);
CREATE INDEX idx_banco_horas_lancamentos_aluno ON public.banco_horas_lancamentos USING btree (aluno_id, data_referencia DESC);
CREATE INDEX idx_banco_horas_lancamentos_frequencia ON public.banco_horas_lancamentos USING btree (frequencia_id);
CREATE INDEX idx_campos_estagio_ativos ON public.campos_estagio USING btree (id) WHERE ((ativo = true) AND (deleted_at IS NULL));
CREATE INDEX idx_campos_estagio_geom ON public.campos_estagio USING gist (geom);
CREATE INDEX idx_comentarios_atividade ON public.comentarios_atividade USING btree (atividade_id, created_at DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_conflitos_aluno ON public.conflitos USING btree (aluno_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_conflitos_campo ON public.conflitos USING btree (campo_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_conversas_participante_1 ON public.conversas USING btree (participante_1_id);
CREATE INDEX idx_conversas_participante_2 ON public.conversas USING btree (participante_2_id);
CREATE INDEX idx_docs_abono ON public.documentos_abono USING btree (abono_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_alocacao_data ON public.frequencias USING btree (alocacao_id, data_registro) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_alocacao_status ON public.frequencias USING btree (alocacao_id, status) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_aluno_data ON public.frequencias USING btree (aluno_id, data_registro DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_data_status ON public.frequencias USING btree (data_registro DESC, status) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_offline_pendentes ON public.frequencias USING btree (origem_offline, sincronizado_em) WHERE ((origem_offline = true) AND (sincronizado_em IS NULL));
CREATE INDEX idx_freq_status ON public.frequencias USING btree (status) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_turno_status ON public.frequencias USING btree (turno_id, status) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_frequencias_aluno_alocacao_data ON public.frequencias USING btree (aluno_id, alocacao_id, data_registro) WHERE (deleted_at IS NULL);
CREATE INDEX idx_freq_historico_frequencia ON public.frequencias_historico_status USING btree (frequencia_id, alterado_em DESC);
CREATE INDEX idx_legislacoes_ativo ON public.legislacoes USING btree (ativo) WHERE (deleted_at IS NULL);
CREATE INDEX idx_lista_atividades_ativo ON public.lista_atividades_padrao USING btree (id) WHERE ((ativo = true) AND (deleted_at IS NULL));
CREATE INDEX idx_mensagens_conversa ON public.mensagens USING btree (conversa_id, created_at DESC);
CREATE INDEX idx_mensagens_nao_lidas ON public.mensagens USING btree (conversa_id) WHERE (lida = false);
CREATE INDEX idx_notif_nao_lidas ON public.notificacoes USING btree (destinatario_id, created_at DESC) WHERE ((lida = false) AND (deleted_at IS NULL));
CREATE INDEX idx_notif_todas ON public.notificacoes USING btree (destinatario_id, created_at DESC) WHERE (deleted_at IS NULL);
CREATE INDEX idx_professor_turmas_campo ON public.professor_turmas USING btree (campo_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_professor_turmas_professor ON public.professor_turmas USING btree (professor_id) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_professor_turmas_professor_campo_data_inicio ON public.professor_turmas USING btree (professor_id, campo_id, data_inicio) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_ratificacoes_frequencia_id ON public.ratificacoes USING btree (frequencia_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_rejeicoes_frequencia ON public.rejeicoes USING btree (frequencia_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_sessoes_expira_em ON public.sessoes USING btree (expira_em) WHERE (revogada = false);
CREATE INDEX idx_sessoes_token_hash ON public.sessoes USING btree (token_hash) WHERE (revogada = false);
CREATE INDEX idx_sessoes_usuario_id ON public.sessoes USING btree (usuario_id);
CREATE INDEX idx_sugestoes_autor ON public.sugestoes USING btree (autor_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_supervisor_campos_campo ON public.supervisor_campos USING btree (campo_id) WHERE (deleted_at IS NULL);
CREATE INDEX idx_supervisor_campos_supervisor ON public.supervisor_campos USING btree (supervisor_id) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_supervisor_campos_supervisor_campo_data_inicio ON public.supervisor_campos USING btree (supervisor_id, campo_id, data_inicio) WHERE (deleted_at IS NULL);
CREATE INDEX idx_termos_ativo ON public.termos USING btree (ativo) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_termos_versao ON public.termos USING btree (versao) WHERE (deleted_at IS NULL);
CREATE INDEX idx_turnos_campo_id ON public.turnos USING btree (campo_id) WHERE ((deleted_at IS NULL) AND (ativo = true));
CREATE INDEX idx_turnos_horarios_turno ON public.turnos_horarios USING btree (turno_id) WHERE (deleted_at IS NULL);
CREATE UNIQUE INDEX uq_turnos_horarios_turno_dia ON public.turnos_horarios USING btree (turno_id, dia_semana) WHERE (deleted_at IS NULL);
CREATE INDEX idx_usuarios_cpf ON public.usuarios USING btree (cpf) WHERE (deleted_at IS NULL);
CREATE INDEX idx_usuarios_perfil ON public.usuarios USING btree (perfil) WHERE ((deleted_at IS NULL) AND (ativo = true));
CREATE INDEX idx_visitas_campo_mes ON public.visitas_tecnicas USING btree (campo_id, timestamp_servidor) WHERE (deleted_at IS NULL);
CREATE INDEX idx_visitas_professor ON public.visitas_tecnicas USING btree (professor_id, campo_id) WHERE (deleted_at IS NULL);

-- -----------------------------------------------------------------------------
-- VIEWS (5)
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW public."vw_alocacoes_ativas_hoje" WITH (security_invoker=on) AS
SELECT al.id AS alocacao_id,
    al.aluno_id,
    al.campo_id,
    al.turno_id,
    ce.nome AS campo_nome,
    ce.latitude,
    ce.longitude,
    ce.raio_metros,
    t.tipo AS turno_tipo,
    th.hora_inicio,
    th.hora_fim,
    th.atravessa_meia_noite
   FROM alocacoes_alunos al
     JOIN campos_estagio ce ON ce.id = al.campo_id AND ce.ativo = true AND ce.deleted_at IS NULL
     JOIN turnos t ON t.id = al.turno_id AND t.ativo = true AND t.deleted_at IS NULL
     JOIN turnos_horarios th ON th.turno_id = t.id AND th.dia_semana = EXTRACT(dow FROM (now() AT TIME ZONE 'America/Fortaleza'::text))::smallint AND th.deleted_at IS NULL
  WHERE al.deleted_at IS NULL AND al.data_inicio <= CURRENT_DATE AND (al.data_fim IS NULL OR al.data_fim >= CURRENT_DATE);

CREATE OR REPLACE VIEW public."vw_contatos_permitidos" WITH (security_invoker=on) AS
SELECT contato_id,
    contato_nome,
    contato_perfil
   FROM fn_listar_contatos_permitidos() fn_listar_contatos_permitidos(contato_id, contato_nome, contato_perfil);

CREATE OR REPLACE VIEW public."vw_pendentes_supervisor" WITH (security_invoker=on) AS
SELECT f.id AS frequencia_id,
    f.aluno_id,
    u.nome AS aluno_nome,
    f.data_registro,
    f.timestamp_servidor,
    f.gps_disponivel,
    f.distancia_metros,
    f.status,
    al.campo_id,
    ce.nome AS campo_nome,
    al.turno_id,
    t.tipo AS turno_tipo,
    sc.supervisor_id
   FROM frequencias f
     JOIN alocacoes_alunos al ON al.id = f.alocacao_id
     JOIN campos_estagio ce ON ce.id = al.campo_id
     JOIN turnos t ON t.id = al.turno_id
     JOIN usuarios u ON u.id = f.aluno_id
     JOIN supervisor_campos sc ON sc.campo_id = al.campo_id AND sc.deleted_at IS NULL AND sc.data_inicio <= CURRENT_DATE AND (sc.data_fim IS NULL OR sc.data_fim >= CURRENT_DATE)
  WHERE f.status = 'pendente_validacao'::status_frequencia_enum AND f.deleted_at IS NULL;

CREATE OR REPLACE VIEW public."vw_percentual_frequencia" WITH (security_invoker=on) AS
SELECT f.aluno_id,
    al.campo_id,
    al.turno_id,
    date_trunc('month'::text, f.data_registro::timestamp with time zone)::date AS mes_referencia,
    count(*) AS total_registros,
    count(*) FILTER (WHERE f.status = ANY (ARRAY['validado'::status_frequencia_enum, 'ratificado'::status_frequencia_enum])) AS presencas_confirmadas,
    count(*) FILTER (WHERE f.status = 'ausente'::status_frequencia_enum) AS ausencias,
    round(count(*) FILTER (WHERE f.status = ANY (ARRAY['validado'::status_frequencia_enum, 'ratificado'::status_frequencia_enum]))::numeric / NULLIF(count(*), 0)::numeric * 100::numeric, 2) AS percentual_frequencia,
    ( SELECT configuracoes.valor::numeric AS valor
           FROM configuracoes
          WHERE configuracoes.chave::text = 'freq_limiar_pct'::text AND configuracoes.deleted_at IS NULL AND (configuracoes.escopo_id = al.campo_id OR configuracoes.escopo_id IS NULL)
          ORDER BY configuracoes.escopo_id
         LIMIT 1) AS limiar_configurado
   FROM frequencias f
     JOIN alocacoes_alunos al ON al.id = f.alocacao_id
  WHERE f.deleted_at IS NULL
  GROUP BY f.aluno_id, al.campo_id, al.turno_id, (date_trunc('month'::text, f.data_registro::timestamp with time zone));

CREATE OR REPLACE VIEW public."vw_usuarios_publico" WITH (security_invoker=on) AS
SELECT id,
    nome,
    perfil,
    ativo
   FROM usuarios
  WHERE deleted_at IS NULL;

-- -----------------------------------------------------------------------------
-- FUNÇÕES (72)
-- -----------------------------------------------------------------------------
-- auth_aal2_ou_ator_menor()
CREATE OR REPLACE FUNCTION public.auth_aal2_ou_ator_menor()
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
BEGIN
    RETURN (
        (auth.jwt() -> 'app_metadata' ->> 'perfil') IN ('aluno', 'supervisor')
        OR
        (auth.jwt() ->> 'aal') = 'aal2'
    );
END;
$function$;

-- auth_get_perfil()
CREATE OR REPLACE FUNCTION public.auth_get_perfil()
 RETURNS perfil_ator_enum
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil perfil_ator_enum;
BEGIN
    SELECT perfil INTO v_perfil
    FROM public.usuarios
    WHERE id          = auth.uid()
      AND ativo       = true
      AND deleted_at  IS NULL
    LIMIT 1;
    RETURN v_perfil;
END;
$function$;

-- auth_get_perfil_jwt()
CREATE OR REPLACE FUNCTION public.auth_get_perfil_jwt()
 RETURNS text
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
BEGIN
    RETURN (auth.jwt() -> 'app_metadata' ->> 'perfil');
END;
$function$;

-- auth_professor_do_campo(uuid)
CREATE OR REPLACE FUNCTION public.auth_professor_do_campo(p_campo_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    RETURN EXISTS (
        SELECT 1 FROM public.professor_turmas
        WHERE professor_id = auth.uid()
          AND campo_id     = p_campo_id
          AND deleted_at   IS NULL
          AND data_inicio  <= CURRENT_DATE
          AND (data_fim IS NULL OR data_fim >= CURRENT_DATE)
    );
END;
$function$;

-- auth_supervisiona_campo(uuid)
CREATE OR REPLACE FUNCTION public.auth_supervisiona_campo(p_campo_id uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    RETURN EXISTS (
        SELECT 1
        FROM public.supervisor_campos
        WHERE supervisor_id = auth.uid()
          AND campo_id      = p_campo_id
          AND deleted_at    IS NULL
          AND data_inicio   <= CURRENT_DATE
          AND (data_fim IS NULL OR data_fim >= CURRENT_DATE)
    );
END;
$function$;

-- fn_avaliacoes_bloqueia_aprovada()
CREATE OR REPLACE FUNCTION public.fn_avaliacoes_bloqueia_aprovada()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF OLD.status = 'aprovada' THEN
        RAISE EXCEPTION
            'SCI: avaliação aprovada é imutável (id=%). Operação % bloqueada.',
            OLD.id, TG_OP;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_avaliacoes_restringe_comentario_validacao()
CREATE OR REPLACE FUNCTION public.fn_avaliacoes_restringe_comentario_validacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF public.auth_get_perfil() != 'coordenacao'
       AND NEW.comentario_validacao IS DISTINCT FROM OLD.comentario_validacao
    THEN
        RAISE EXCEPTION
            'SCI: comentario_validacao só pode ser alterado pela coordenação. '
            'Perfil atual: %', public.auth_get_perfil();
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_avaliacoes_restringe_coordenacao()
CREATE OR REPLACE FUNCTION public.fn_avaliacoes_restringe_coordenacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF public.auth_get_perfil() = 'coordenacao' THEN
        IF NEW.aluno_id             IS DISTINCT FROM OLD.aluno_id
        OR NEW.avaliador_id         IS DISTINCT FROM OLD.avaliador_id
        OR NEW.alocacao_id          IS DISTINCT FROM OLD.alocacao_id
        OR NEW.tipo                 IS DISTINCT FROM OLD.tipo
        OR NEW.periodo_referencia   IS DISTINCT FROM OLD.periodo_referencia
        OR NEW.nota_geral           IS DISTINCT FROM OLD.nota_geral
        OR NEW.pontos_positivos     IS DISTINCT FROM OLD.pontos_positivos
        OR NEW.pontos_melhoria      IS DISTINCT FROM OLD.pontos_melhoria
        OR NEW.comentario_livre     IS DISTINCT FROM OLD.comentario_livre
        THEN
            RAISE EXCEPTION
                'SCI: coordenacao só pode alterar status, comentario_validacao '
                'e deleted_at em avaliacoes. Demais campos são somente leitura '
                'para este perfil (RLS-SPRINT3-02 — aguardando confirmação PO/BA).';
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_avaliar_confianca_gps()
CREATE OR REPLACE FUNCTION public.fn_avaliar_confianca_gps()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.nivel_confianca_gps IS DISTINCT FROM 3 THEN
        IF NEW.gps_disponivel = false THEN
            NEW.nivel_confianca_gps := 0;
        ELSIF NEW.mock_location_detectado = true
           OR (NEW.velocidade_ms IS NOT NULL AND NEW.velocidade_ms > 5.0)
        THEN
            NEW.nivel_confianca_gps := 1;
        ELSE
            NEW.nivel_confianca_gps := 2;
        END IF;
    END IF;

    IF NEW.timestamp_saida_servidor IS NOT NULL
       AND (TG_OP = 'INSERT' OR OLD.timestamp_saida_servidor IS NULL)
       AND NEW.nivel_confianca_gps_saida IS DISTINCT FROM 3
    THEN
        IF NEW.gps_saida_disponivel IS NOT TRUE THEN
            NEW.nivel_confianca_gps_saida := 0;
        ELSIF NEW.mock_location_saida_detectado = true
           OR (NEW.velocidade_saida_ms IS NOT NULL AND NEW.velocidade_saida_ms > 5.0)
        THEN
            NEW.nivel_confianca_gps_saida := 1;
        ELSE
            NEW.nivel_confianca_gps_saida := 2;
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_avaliar_confianca_gps_visita()
CREATE OR REPLACE FUNCTION public.fn_avaliar_confianca_gps_visita()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.gps_disponivel = false THEN
        NEW.nivel_confianca_gps := 0;
    ELSIF NEW.mock_location_detectado = true
       OR (NEW.velocidade_ms IS NOT NULL AND NEW.velocidade_ms > 5.0)
    THEN
        NEW.nivel_confianca_gps := 1;
    ELSE
        NEW.nivel_confianca_gps := 2;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_calcula_distancia_campo(uuid,numeric,numeric)
CREATE OR REPLACE FUNCTION public.fn_calcula_distancia_campo(p_campo_id uuid, p_lat numeric, p_lng numeric)
 RETURNS TABLE(distancia_metros numeric, dentro_do_raio boolean, raio_metros integer)
 LANGUAGE plpgsql
 SET search_path TO 'public', 'topology'
AS $function$
DECLARE
    v_campo_geom GEOGRAPHY;
    v_raio       INTEGER;
    v_dist       DECIMAL(8,2);
BEGIN
    SELECT geom, campos_estagio.raio_metros INTO v_campo_geom, v_raio
    FROM public.campos_estagio WHERE id = p_campo_id;

    IF v_campo_geom IS NULL THEN
        RETURN QUERY SELECT NULL::DECIMAL, NULL::BOOLEAN, NULL::INTEGER;
        RETURN;
    END IF;

    v_dist := ST_Distance(ST_MakePoint(p_lng, p_lat)::geography, v_campo_geom)::DECIMAL(8,2);

    RETURN QUERY SELECT v_dist,
        ST_DWithin(ST_MakePoint(p_lng, p_lat)::geography, v_campo_geom, v_raio),
        v_raio;
END;
$function$;

-- fn_compilar_dados_aluno(uuid,date,date)
CREATE OR REPLACE FUNCTION public.fn_compilar_dados_aluno(p_aluno_id uuid, p_data_inicio date, p_data_fim date)
 RETURNS TABLE(aluno_id uuid, percentual_frequencia numeric, atividades_registradas bigint, atividades_validadas bigint, nota_media_do_interno numeric, nota_autoavaliacao smallint, termos_aceitos boolean, campo_estagio_id uuid, campo_estagio_nome character varying)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil     perfil_ator_enum;
    v_tem_acesso BOOLEAN := false;
BEGIN
    v_perfil := public.auth_get_perfil();

    IF v_perfil = 'aluno' AND p_aluno_id = auth.uid() THEN
        v_tem_acesso := true;
    ELSIF v_perfil = 'professor' THEN
        v_tem_acesso := EXISTS (
            SELECT 1 FROM public.alocacoes_alunos al
            WHERE al.aluno_id     = p_aluno_id
              AND al.deleted_at   IS NULL
              AND al.data_inicio  <= p_data_fim
              AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
              AND public.auth_professor_do_campo(al.campo_id)
        );
    ELSIF v_perfil = 'coordenacao' THEN
        v_tem_acesso := true;
    END IF;
    -- Ator 2 (supervisor): sem acesso — não listado no briefing (decisão a).

    IF NOT v_tem_acesso THEN
        RAISE EXCEPTION 'acesso_negado_compilacao'
            USING DETAIL = 'Chamador não tem permissão para compilar '
                            'dados deste aluno neste período.';
    END IF;

    RETURN QUERY
    SELECT
        p_aluno_id,

        -- Percentual de frequência — mesma regra de
        -- vw_percentual_frequencia: abonado_pend_ratificacao conta
        -- como ausência provisória (não entra no numerador).
        (SELECT ROUND(
             COUNT(*) FILTER (WHERE f.status IN ('validado','ratificado'))::NUMERIC
             / NULLIF(COUNT(*), 0) * 100, 2)
         FROM public.frequencias f
         WHERE f.aluno_id = p_aluno_id
           AND f.data_registro BETWEEN p_data_inicio AND p_data_fim
           AND f.deleted_at IS NULL),

        (SELECT COUNT(*) FROM public.atividades a
         WHERE a.aluno_id = p_aluno_id
           AND a.data_registro BETWEEN p_data_inicio AND p_data_fim
           AND a.deleted_at IS NULL),

        (SELECT COUNT(*) FILTER (WHERE a.status = 'validado')
         FROM public.atividades a
         WHERE a.aluno_id = p_aluno_id
           AND a.data_registro BETWEEN p_data_inicio AND p_data_fim
           AND a.deleted_at IS NULL),

        (SELECT AVG(av.nota_geral)::NUMERIC(4,2)
         FROM public.avaliacoes av
         WHERE av.aluno_id = p_aluno_id
           AND av.tipo = 'do_interno'
           AND av.status IN ('validada', 'aprovada')
           AND av.periodo_referencia BETWEEN
               DATE_TRUNC('month', p_data_inicio)::DATE
               AND DATE_TRUNC('month', p_data_fim)::DATE
           AND av.deleted_at IS NULL),
        -- AVG de conjunto vazio retorna NULL nativamente — satisfaz
        -- "sem avaliação no período → null, não zero".

        (SELECT av.nota_geral
         FROM public.avaliacoes av
         WHERE av.aluno_id = p_aluno_id
           AND av.tipo = 'autoavaliacao'
           AND av.status IN ('validada', 'aprovada')
           AND av.periodo_referencia BETWEEN
               DATE_TRUNC('month', p_data_inicio)::DATE
               AND DATE_TRUNC('month', p_data_fim)::DATE
           AND av.deleted_at IS NULL
         ORDER BY av.periodo_referencia DESC
         LIMIT 1),

        (SELECT u.versao_termos_aceita IS NOT DISTINCT FROM t.versao
         FROM public.usuarios u
         LEFT JOIN public.termos t ON t.ativo = true AND t.deleted_at IS NULL
         WHERE u.id = p_aluno_id),
        -- IS NOT DISTINCT FROM: NULL=NULL conta como aceito apenas
        -- quando não há termo ativo (nada a aceitar). Se há termo
        -- ativo e o aluno nunca aceitou (versao_termos_aceita NULL),
        -- retorna false corretamente.

        (SELECT al.campo_id FROM public.alocacoes_alunos al
         WHERE al.aluno_id = p_aluno_id AND al.deleted_at IS NULL
           AND al.data_inicio <= p_data_fim
           AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
         ORDER BY al.data_inicio DESC LIMIT 1),

        (SELECT ce.nome FROM public.alocacoes_alunos al
         JOIN public.campos_estagio ce ON ce.id = al.campo_id
         WHERE al.aluno_id = p_aluno_id AND al.deleted_at IS NULL
           AND al.data_inicio <= p_data_fim
           AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
         ORDER BY al.data_inicio DESC LIMIT 1);
END;
$function$;

-- fn_criar_abono(uuid,text,character varying,text,character varying,integer)
CREATE OR REPLACE FUNCTION public.fn_criar_abono(p_frequencia_id uuid, p_justificativa text, p_nome_arquivo character varying, p_caminho_referencia text, p_mime_type character varying, p_tamanho_bytes integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_abono_id UUID;
    v_perfil   perfil_ator_enum;
BEGIN
    v_perfil := public.auth_get_perfil();
    IF v_perfil NOT IN ('supervisor', 'professor') THEN
        RAISE EXCEPTION 'perfil_nao_autorizado'
            USING DETAIL = 'Apenas supervisor ou professor podem criar abono.';
    END IF;
    IF v_perfil = 'supervisor' AND NOT EXISTS (
        SELECT 1
        FROM public.frequencias f
        JOIN public.alocacoes_alunos al ON al.id = f.alocacao_id
        WHERE f.id = p_frequencia_id
          AND public.auth_supervisiona_campo(al.campo_id)
    ) THEN
        RAISE EXCEPTION 'fora_do_escopo_supervisor'
            USING DETAIL = 'Supervisor não supervisiona o campo desta frequência.';
    END IF;
    INSERT INTO public.abonos
        (frequencia_id, abonado_por, justificativa, created_by)
    VALUES
        (p_frequencia_id, auth.uid(), p_justificativa, auth.uid())
    RETURNING id INTO v_abono_id;
    INSERT INTO public.documentos_abono
        (abono_id, nome_arquivo, caminho_referencia, mime_type,
         tamanho_bytes, created_by)
    VALUES
        (v_abono_id, p_nome_arquivo, p_caminho_referencia, p_mime_type,
         p_tamanho_bytes, auth.uid());
    RETURN v_abono_id;
END;
$function$;

-- fn_criar_perfil_usuario(uuid,character varying,character varying,perfil_ator_enum,character varying)
CREATE OR REPLACE FUNCTION public.fn_criar_perfil_usuario(p_id uuid, p_cpf character varying, p_nome character varying, p_perfil perfil_ator_enum, p_email character varying DEFAULT NULL::character varying)
 RETURNS usuarios
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_usuario public.usuarios;
BEGIN
    -- Guarda primária: IS DISTINCT FROM garante que NULL (anon) dispara o RAISE
    IF public.auth_get_perfil() IS DISTINCT FROM 'coordenacao'::perfil_ator_enum THEN
        RAISE EXCEPTION 'apenas_coordenacao'
            USING DETAIL = 'Criação de usuários é exclusiva do Ator 4 (coordenação). '
                           'Perfil detectado: '
                           || COALESCE(public.auth_get_perfil()::text, 'não autenticado');
    END IF;

    IF p_perfil = 'coordenacao' THEN
        RAISE EXCEPTION 'perfil_nao_permitido'
            USING DETAIL = 'Coordenação não pode ser criada via aplicação.';
    END IF;

    IF EXISTS (SELECT 1 FROM public.usuarios WHERE cpf = p_cpf) THEN
        RAISE EXCEPTION 'cpf_ja_cadastrado'
            USING DETAIL = format('CPF %s já possui cadastro no sistema.', p_cpf);
    END IF;

    INSERT INTO public.usuarios (id, cpf, nome, perfil, email, created_by)
    VALUES (p_id, p_cpf, p_nome, p_perfil, p_email, auth.uid())
    RETURNING * INTO v_usuario;

    RETURN v_usuario;
END;
$function$;

-- fn_desativa_outros_termos()
CREATE OR REPLACE FUNCTION public.fn_desativa_outros_termos()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.ativo = true THEN
        UPDATE public.termos
        SET ativo = false, updated_by = COALESCE(auth.uid(), NEW.updated_by)
        WHERE id != NEW.id AND ativo = true AND deleted_at IS NULL;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_lancar_banco_horas(uuid,uuid,numeric,date)
CREATE OR REPLACE FUNCTION public.fn_lancar_banco_horas(p_aluno_id uuid, p_frequencia_id uuid, p_horas_trabalhadas numeric, p_data_referencia date)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_carga_diaria   NUMERIC;
    v_extra_max      NUMERIC;
    v_saldo_atual    NUMERIC;
    v_deficit_dia    NUMERIC;
    v_excedente      NUMERIC;
    v_credito        NUMERIC;
    v_novo_saldo     NUMERIC;
BEGIN
    SELECT valor::NUMERIC INTO v_carga_diaria
    FROM public.configuracoes
    WHERE chave = 'carga_horaria_diaria_horas' AND deleted_at IS NULL;

    SELECT valor::NUMERIC INTO v_extra_max
    FROM public.configuracoes
    WHERE chave = 'carga_horaria_extra_max_horas' AND deleted_at IS NULL;

    INSERT INTO public.banco_horas_aluno (aluno_id, saldo_horas)
    VALUES (p_aluno_id, 0)
    ON CONFLICT (aluno_id) DO NOTHING;

    SELECT saldo_horas INTO v_saldo_atual
    FROM public.banco_horas_aluno
    WHERE aluno_id = p_aluno_id
    FOR UPDATE;

    IF p_horas_trabalhadas IS NULL THEN
        v_novo_saldo := v_saldo_atual - v_carga_diaria;

        UPDATE public.banco_horas_aluno
        SET saldo_horas = v_novo_saldo, updated_at = NOW()
        WHERE aluno_id = p_aluno_id;

        INSERT INTO public.banco_horas_lancamentos
            (aluno_id, frequencia_id, tipo, horas, saldo_resultante, data_referencia)
        VALUES
            (p_aluno_id, p_frequencia_id, 'debito_falta_completa',
             v_carga_diaria, v_novo_saldo, p_data_referencia);

        RETURN;
    END IF;

    IF p_horas_trabalhadas < v_carga_diaria THEN
        v_deficit_dia := v_carga_diaria - p_horas_trabalhadas;
        v_novo_saldo  := v_saldo_atual - v_deficit_dia;

        UPDATE public.banco_horas_aluno
        SET saldo_horas = v_novo_saldo, updated_at = NOW()
        WHERE aluno_id = p_aluno_id;

        INSERT INTO public.banco_horas_lancamentos
            (aluno_id, frequencia_id, tipo, horas, saldo_resultante, data_referencia)
        VALUES
            (p_aluno_id, p_frequencia_id, 'debito_saida_antecipada',
             v_deficit_dia, v_novo_saldo, p_data_referencia);

        RETURN;
    END IF;

    v_excedente := p_horas_trabalhadas - v_carga_diaria;

    IF v_saldo_atual < 0 AND v_excedente > 0 THEN
        v_credito := LEAST(v_excedente, v_extra_max, ABS(v_saldo_atual));
        v_novo_saldo := v_saldo_atual + v_credito;

        UPDATE public.banco_horas_aluno
        SET saldo_horas = v_novo_saldo, updated_at = NOW()
        WHERE aluno_id = p_aluno_id;

        INSERT INTO public.banco_horas_lancamentos
            (aluno_id, frequencia_id, tipo, horas, saldo_resultante, data_referencia)
        VALUES
            (p_aluno_id, p_frequencia_id, 'credito_abatimento',
             v_credito, v_novo_saldo, p_data_referencia);
    END IF;
END;
$function$;

-- fn_listar_contatos_permitidos()
CREATE OR REPLACE FUNCTION public.fn_listar_contatos_permitidos()
 RETURNS TABLE(contato_id uuid, contato_nome character varying, contato_perfil perfil_ator_enum)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    RETURN QUERY
    SELECT u.id, u.nome, u.perfil
    FROM public.usuarios u
    WHERE u.id != auth.uid()
      AND u.ativo = true
      AND u.deleted_at IS NULL
      AND public.fn_pode_conversar(auth.uid(), u.id);
END;
$function$;

-- fn_normaliza_participantes_conversa()
CREATE OR REPLACE FUNCTION public.fn_normaliza_participantes_conversa()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
    v_temp UUID;
BEGIN
    IF NEW.participante_1_id > NEW.participante_2_id THEN
        v_temp := NEW.participante_1_id;
        NEW.participante_1_id := NEW.participante_2_id;
        NEW.participante_2_id := v_temp;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_notifica_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_notifica_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_destinatario RECORD;
    v_titulo       VARCHAR(255);
    v_corpo        TEXT;
    v_campo_id     UUID;
BEGIN
    -- FIX BUG-NOTIF-001: UPDATE idempotente (status não mudou de
    -- fato) não deve gerar nenhuma notificação.
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NEW.status = 'submetida' AND OLD.status = 'rascunho' THEN
        v_titulo := 'Nova avaliação submetida';
        v_corpo  := format(
            'Uma avaliação do tipo ''%s'' foi submetida e aguarda validação.',
            NEW.tipo
        );
        INSERT INTO public.notificacoes
            (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
        SELECT id, 'avaliacao_submetida', v_titulo, v_corpo, 'avaliacao', NEW.id,
               COALESCE(auth.uid(), NEW.updated_by, NEW.created_by)
        FROM public.usuarios
        WHERE perfil = 'coordenacao' AND ativo = true AND deleted_at IS NULL;

    ELSIF NEW.status IN ('validada', 'aprovada') THEN
        v_titulo := CASE NEW.status WHEN 'validada' THEN 'Avaliação validada' ELSE 'Avaliação aprovada' END;
        v_corpo := format('Sua avaliação do tipo ''%s'' foi %s.',
            NEW.tipo, CASE NEW.status WHEN 'validada' THEN 'validada' ELSE 'aprovada' END);

        INSERT INTO public.notificacoes
            (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
        VALUES
            (NEW.aluno_id,
             CASE NEW.status WHEN 'validada' THEN 'avaliacao_validada' ELSE 'avaliacao_aprovada' END,
             v_titulo, v_corpo, 'avaliacao', NEW.id,
             COALESCE(auth.uid(), NEW.updated_by, NEW.created_by));

        SELECT al.campo_id INTO v_campo_id
        FROM public.alocacoes_alunos al WHERE al.id = NEW.alocacao_id;

        IF v_campo_id IS NOT NULL THEN
            FOR v_destinatario IN
                SELECT pt.professor_id AS id
                FROM public.professor_turmas pt
                WHERE pt.campo_id = v_campo_id
                  AND pt.deleted_at IS NULL
                  AND pt.data_inicio <= CURRENT_DATE
                  AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
            LOOP
                INSERT INTO public.notificacoes
                    (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
                VALUES
                    (v_destinatario.id,
                     CASE NEW.status WHEN 'validada' THEN 'avaliacao_validada' ELSE 'avaliacao_aprovada' END,
                     format('Avaliação de aluno sob sua supervisão %s',
                            CASE NEW.status WHEN 'validada' THEN 'validada' ELSE 'aprovada' END),
                     format('A avaliação do tipo ''%s'' de um aluno sob sua supervisão foi %s.',
                            NEW.tipo, CASE NEW.status WHEN 'validada' THEN 'validada' ELSE 'aprovada' END),
                     'avaliacao', NEW.id,
                     COALESCE(auth.uid(), NEW.updated_by, NEW.created_by));
            END LOOP;
        END IF;

    ELSIF NEW.status = 'rascunho' AND OLD.status = 'submetida' THEN
        v_titulo := 'Avaliação devolvida';
        v_corpo  := format('Sua avaliação do tipo ''%s'' foi devolvida pela coordenação: %s',
            NEW.tipo, NEW.comentario_validacao);
        INSERT INTO public.notificacoes
            (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
        VALUES
            (NEW.avaliador_id, 'avaliacao_devolvida', v_titulo, v_corpo,
             'avaliacao', NEW.id, COALESCE(auth.uid(), NEW.updated_by, NEW.created_by));
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_notifica_nova_mensagem()
CREATE OR REPLACE FUNCTION public.fn_notifica_nova_mensagem()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_destinatario_id UUID;
    v_remetente_nome  VARCHAR;
BEGIN
    -- Descobre o outro participante da conversa (nunca o remetente)
    SELECT CASE
               WHEN c.participante_1_id = NEW.remetente_id THEN c.participante_2_id
               ELSE c.participante_1_id
           END
    INTO v_destinatario_id
    FROM public.conversas c
    WHERE c.id = NEW.conversa_id;

    -- Guarda de segurança: conversa inexistente/órfã não gera notificação
    IF v_destinatario_id IS NULL THEN
        RETURN NEW;
    END IF;

    -- Anti-duplicação: já existe notificação não lida desta mesma
    -- conversa para o destinatário? Não cria outra.
    IF EXISTS (
        SELECT 1 FROM public.notificacoes n
        WHERE n.destinatario_id = v_destinatario_id
          AND n.referencia_tipo = 'conversa'
          AND n.referencia_id   = NEW.conversa_id
          AND n.lida            = false
          AND n.deleted_at      IS NULL
    ) THEN
        RETURN NEW;
    END IF;

    SELECT nome INTO v_remetente_nome
    FROM public.usuarios
    WHERE id = NEW.remetente_id;

    INSERT INTO public.notificacoes
        (destinatario_id, tipo, titulo, corpo, referencia_tipo, referencia_id, created_by)
    VALUES
        (v_destinatario_id,
         'nova_mensagem',
         'Nova mensagem',
         format('%s enviou uma nova mensagem.', COALESCE(v_remetente_nome, 'Alguém')),
         'conversa',
         NEW.conversa_id,
         NEW.remetente_id);

    RETURN NEW;
END;
$function$;

-- fn_pode_conversar(uuid,uuid)
CREATE OR REPLACE FUNCTION public.fn_pode_conversar(p_user_a uuid, p_user_b uuid)
 RETURNS boolean
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil_a      perfil_ator_enum;
    v_perfil_b      perfil_ator_enum;
    v_aluno_id      UUID;
    v_supervisor_id UUID;
    v_professor_id  UUID;
BEGIN
    IF p_user_a = p_user_b THEN
        RETURN false;
    END IF;

    SELECT perfil INTO v_perfil_a FROM public.usuarios
    WHERE id = p_user_a AND ativo = true AND deleted_at IS NULL;

    SELECT perfil INTO v_perfil_b FROM public.usuarios
    WHERE id = p_user_b AND ativo = true AND deleted_at IS NULL;

    IF v_perfil_a IS NULL OR v_perfil_b IS NULL THEN
        RETURN false;
    END IF;

    IF v_perfil_a = 'coordenacao' OR v_perfil_b = 'coordenacao' THEN
        RETURN true;
    END IF;

    IF v_perfil_a = v_perfil_b THEN
        RETURN false;
    END IF;

    IF (v_perfil_a = 'aluno' AND v_perfil_b = 'supervisor')
       OR (v_perfil_a = 'supervisor' AND v_perfil_b = 'aluno')
    THEN
        v_aluno_id      := CASE WHEN v_perfil_a = 'aluno' THEN p_user_a ELSE p_user_b END;
        v_supervisor_id := CASE WHEN v_perfil_a = 'supervisor' THEN p_user_a ELSE p_user_b END;
        RETURN EXISTS (
            SELECT 1 FROM public.alocacoes_alunos al
            JOIN public.supervisor_campos sc ON sc.campo_id = al.campo_id
            WHERE al.aluno_id       = v_aluno_id AND al.deleted_at IS NULL
              AND sc.supervisor_id  = v_supervisor_id AND sc.deleted_at IS NULL
              AND sc.data_inicio    <= CURRENT_DATE
              AND (sc.data_fim IS NULL OR sc.data_fim >= CURRENT_DATE)
        );
    END IF;

    IF (v_perfil_a = 'aluno' AND v_perfil_b = 'professor')
       OR (v_perfil_a = 'professor' AND v_perfil_b = 'aluno')
    THEN
        v_aluno_id     := CASE WHEN v_perfil_a = 'aluno' THEN p_user_a ELSE p_user_b END;
        v_professor_id := CASE WHEN v_perfil_a = 'professor' THEN p_user_a ELSE p_user_b END;
        RETURN EXISTS (
            SELECT 1 FROM public.alocacoes_alunos al
            JOIN public.professor_turmas pt ON pt.campo_id = al.campo_id
            WHERE al.aluno_id      = v_aluno_id AND al.deleted_at IS NULL
              AND pt.professor_id  = v_professor_id AND pt.deleted_at IS NULL
              AND pt.data_inicio   <= CURRENT_DATE
              AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
        );
    END IF;

    IF (v_perfil_a = 'supervisor' AND v_perfil_b = 'professor')
       OR (v_perfil_a = 'professor' AND v_perfil_b = 'supervisor')
    THEN
        v_supervisor_id := CASE WHEN v_perfil_a = 'supervisor' THEN p_user_a ELSE p_user_b END;
        v_professor_id  := CASE WHEN v_perfil_a = 'professor' THEN p_user_a ELSE p_user_b END;
        RETURN EXISTS (
            SELECT 1 FROM public.supervisor_campos sc
            JOIN public.professor_turmas pt ON pt.campo_id = sc.campo_id
            WHERE sc.supervisor_id = v_supervisor_id AND sc.deleted_at IS NULL
              AND sc.data_inicio   <= CURRENT_DATE
              AND (sc.data_fim IS NULL OR sc.data_fim >= CURRENT_DATE)
              AND pt.professor_id  = v_professor_id AND pt.deleted_at IS NULL
              AND pt.data_inicio   <= CURRENT_DATE
              AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
        );
    END IF;

    RETURN false;
END;
$function$;

-- fn_processar_ausencia_banco_horas()
CREATE OR REPLACE FUNCTION public.fn_processar_ausencia_banco_horas()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.status = 'ausente' THEN
        PERFORM public.fn_lancar_banco_horas(
            NEW.aluno_id, NEW.id, NULL, NEW.data_registro
        );
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_processar_checkout_banco_horas()
CREATE OR REPLACE FUNCTION public.fn_processar_checkout_banco_horas()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.timestamp_saida_servidor IS NOT NULL
       AND OLD.timestamp_saida_servidor IS NULL
    THEN
        PERFORM public.fn_lancar_banco_horas(
            NEW.aluno_id, NEW.id, NEW.horas_trabalhadas, NEW.data_registro
        );
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_registra_status_inicial()
CREATE OR REPLACE FUNCTION public.fn_registra_status_inicial()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    INSERT INTO public.frequencias_historico_status
        (frequencia_id, status_anterior, status_novo, alterado_por, alterado_em)
    VALUES
        (NEW.id, NULL, NEW.status, NEW.created_by, NOW());
    RETURN NEW;
END;
$function$;

-- fn_registra_status_inicial_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_registra_status_inicial_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    INSERT INTO public.avaliacoes_historico_status
        (avaliacao_id, status_anterior, status_novo, alterado_por, alterado_em)
    VALUES
        (NEW.id, NULL, NEW.status,
         COALESCE(auth.uid(), NEW.created_by), NOW());
    RETURN NEW;
END;
$function$;

-- fn_relatorio_atividades(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_atividades(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(aluno_id uuid, aluno_nome character varying, campo_id uuid, tipo character varying, atividade_nome text, status status_atividade_enum, data_registro date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        a.aluno_id, u.nome, al.campo_id, a.tipo,
        COALESCE(lap.nome, a.descricao_outra),
        a.status, a.data_registro
    FROM public.atividades a
    JOIN public.usuarios u          ON u.id  = a.aluno_id
    JOIN public.alocacoes_alunos al ON al.id = a.alocacao_id
    LEFT JOIN public.lista_atividades_padrao lap ON lap.id = a.lista_atividade_id
    WHERE a.data_registro BETWEEN p_data_inicio AND p_data_fim
      AND (p_campo_id IS NULL OR al.campo_id = p_campo_id)
      AND a.deleted_at IS NULL;
    -- Sem role gate: RLS de atividades já restringe por perfil (mesmo
    -- padrão de frequencias).
$function$;

-- fn_relatorio_avaliacoes(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_avaliacoes(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(aluno_id uuid, aluno_nome character varying, avaliador_nome character varying, tipo tipo_avaliacao_enum, status status_avaliacao_enum, nota_geral smallint, periodo_referencia date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        av.aluno_id, u_aluno.nome, u_avaliador.nome,
        av.tipo, av.status, av.nota_geral, av.periodo_referencia
    FROM public.avaliacoes av
    JOIN public.usuarios u_aluno      ON u_aluno.id = av.aluno_id
    JOIN public.usuarios u_avaliador  ON u_avaliador.id = av.avaliador_id
    JOIN public.alocacoes_alunos al   ON al.id = av.alocacao_id
    WHERE av.periodo_referencia BETWEEN
              DATE_TRUNC('month', p_data_inicio)::DATE
          AND DATE_TRUNC('month', p_data_fim)::DATE
      AND (p_campo_id IS NULL OR al.campo_id = p_campo_id)
      AND av.deleted_at IS NULL
      AND public.auth_get_perfil_jwt() IN ('professor', 'coordenacao');
      -- Role gate: este relatório é mais amplo que o acesso normal a
      -- avaliacoes (que permite Ator 1 ver setorial/autoavaliacao
      -- próprias) — o requisito de negócio restringe o RELATÓRIO
      -- especificamente a Ator 3/4.
$function$;

-- fn_relatorio_frequencia(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_frequencia(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(aluno_id uuid, aluno_nome character varying, campo_id uuid, campo_nome character varying, turno_tipo tipo_turno_enum, data_registro date, status status_frequencia_enum, distancia_metros numeric, gps_disponivel boolean)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        f.aluno_id, u.nome, al.campo_id, ce.nome,
        t.tipo, f.data_registro, f.status,
        f.distancia_metros, f.gps_disponivel
    FROM public.frequencias f
    JOIN public.usuarios u          ON u.id  = f.aluno_id
    JOIN public.alocacoes_alunos al ON al.id = f.alocacao_id
    JOIN public.campos_estagio ce   ON ce.id = al.campo_id
    JOIN public.turnos t            ON t.id  = f.turno_id
    WHERE f.data_registro BETWEEN p_data_inicio AND p_data_fim
      AND (p_campo_id IS NULL OR al.campo_id = p_campo_id)
      AND f.deleted_at IS NULL;
$function$;

-- fn_relatorio_internos_em_campo(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_internos_em_campo(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(aluno_id uuid, aluno_nome character varying, campo_id uuid, campo_nome character varying, turno_tipo tipo_turno_enum, data_inicio date, data_fim date)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        al.aluno_id, u.nome, al.campo_id, ce.nome,
        t.tipo, al.data_inicio, al.data_fim
    FROM public.alocacoes_alunos al
    JOIN public.usuarios u        ON u.id  = al.aluno_id
    JOIN public.campos_estagio ce ON ce.id = al.campo_id
    JOIN public.turnos t          ON t.id  = al.turno_id
    WHERE al.data_inicio <= p_data_fim
      AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
      AND (p_campo_id IS NULL OR al.campo_id = p_campo_id)
      AND al.deleted_at IS NULL
      AND public.auth_get_perfil_jwt() IN ('professor', 'coordenacao');
$function$;

-- fn_relatorio_locais_estagio(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_locais_estagio(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(campo_id uuid, campo_nome character varying, ativo boolean, alunos_alocados bigint, supervisores bigint)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        ce.id, ce.nome, ce.ativo,
        COUNT(DISTINCT al.aluno_id)      FILTER (WHERE al.deleted_at IS NULL),
        COUNT(DISTINCT sc.supervisor_id) FILTER (WHERE sc.deleted_at IS NULL)
    FROM public.campos_estagio ce
    LEFT JOIN public.alocacoes_alunos al
        ON al.campo_id = ce.id
       AND al.data_inicio <= p_data_fim
       AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
    LEFT JOIN public.supervisor_campos sc
        ON sc.campo_id = ce.id
       AND sc.data_inicio <= p_data_fim
       AND (sc.data_fim IS NULL OR sc.data_fim >= p_data_inicio)
    WHERE (p_campo_id IS NULL OR ce.id = p_campo_id)
      AND ce.deleted_at IS NULL
      AND public.auth_get_perfil_jwt() IN ('professor', 'coordenacao')
      -- Role gate explícito: campos_estagio.SELECT é aberto a todos
      -- os atores (Sprint 1), então este relatório precisa da própria
      -- restrição — não herda de RLS de tabela alguma.
    GROUP BY ce.id, ce.nome, ce.ativo;
$function$;

-- fn_relatorio_supervisores(date,date,uuid)
CREATE OR REPLACE FUNCTION public.fn_relatorio_supervisores(p_data_inicio date, p_data_fim date, p_campo_id uuid DEFAULT NULL::uuid)
 RETURNS TABLE(supervisor_id uuid, supervisor_nome character varying, campo_id uuid, campo_nome character varying, alunos_sob_supervisao bigint)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        sc.supervisor_id, u.nome, sc.campo_id, ce.nome,
        COUNT(DISTINCT al.aluno_id) FILTER (WHERE al.deleted_at IS NULL)
    FROM public.supervisor_campos sc
    JOIN public.usuarios u        ON u.id  = sc.supervisor_id
    JOIN public.campos_estagio ce ON ce.id = sc.campo_id
    LEFT JOIN public.alocacoes_alunos al
        ON al.campo_id = sc.campo_id
       AND al.data_inicio <= p_data_fim
       AND (al.data_fim IS NULL OR al.data_fim >= p_data_inicio)
    WHERE sc.data_inicio <= p_data_fim
      AND (sc.data_fim IS NULL OR sc.data_fim >= p_data_inicio)
      AND (p_campo_id IS NULL OR sc.campo_id = p_campo_id)
      AND sc.deleted_at IS NULL
      AND public.auth_get_perfil_jwt() IN ('professor', 'coordenacao')
    GROUP BY sc.supervisor_id, u.nome, sc.campo_id, ce.nome;
$function$;

-- fn_restricao_colunas_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_restricao_colunas_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil perfil_ator_enum;
BEGIN
    v_perfil := public.auth_get_perfil();

    -- Coordenação: nunca altera campos de conteúdo
    IF v_perfil = 'coordenacao' THEN
        IF NEW.nota_geral       IS DISTINCT FROM OLD.nota_geral
        OR NEW.pontos_positivos IS DISTINCT FROM OLD.pontos_positivos
        OR NEW.pontos_melhoria  IS DISTINCT FROM OLD.pontos_melhoria
        OR NEW.comentario_livre IS DISTINCT FROM OLD.comentario_livre
        OR NEW.avaliador_id     IS DISTINCT FROM OLD.avaliador_id
        OR NEW.aluno_id         IS DISTINCT FROM OLD.aluno_id
        OR NEW.tipo             IS DISTINCT FROM OLD.tipo
        OR NEW.alocacao_id      IS DISTINCT FROM OLD.alocacao_id
        THEN
            RAISE EXCEPTION
                'SCI: coordenação pode alterar apenas status e '
                'comentario_validacao em avaliações.';
        END IF;
    END IF;

    -- Professor: restrição quando NÃO está editando rascunho próprio
    IF v_perfil = 'professor' THEN
        IF NOT (OLD.avaliador_id = auth.uid() AND OLD.status = 'rascunho') THEN
            IF NEW.nota_geral       IS DISTINCT FROM OLD.nota_geral
            OR NEW.pontos_positivos IS DISTINCT FROM OLD.pontos_positivos
            OR NEW.pontos_melhoria  IS DISTINCT FROM OLD.pontos_melhoria
            OR NEW.comentario_livre IS DISTINCT FROM OLD.comentario_livre
            OR NEW.avaliador_id     IS DISTINCT FROM OLD.avaliador_id
            OR NEW.aluno_id         IS DISTINCT FROM OLD.aluno_id
            OR NEW.tipo             IS DISTINCT FROM OLD.tipo
            OR NEW.alocacao_id      IS DISTINCT FROM OLD.alocacao_id
            THEN
                RAISE EXCEPTION
                    'SCI: professor pode alterar campos de conteúdo apenas '
                    'em avaliações próprias com status ''rascunho''.';
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_revoga_sessoes_ao_desativar()
CREATE OR REPLACE FUNCTION public.fn_revoga_sessoes_ao_desativar()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.ativo = false AND OLD.ativo = true THEN
        UPDATE public.sessoes
        SET revogada    = true,
            revogada_em = NOW(),
            updated_by  = COALESCE(auth.uid(), NEW.updated_by),
            updated_at  = NOW()
        WHERE usuario_id = NEW.id
          AND revogada    = false;

        -- NOVO: bloqueia autenticação de fato no GoTrue.
        UPDATE auth.users
        SET banned_until = 'infinity'
        WHERE id = NEW.id;

    ELSIF NEW.ativo = true AND OLD.ativo = false THEN
        -- Reativação: libera login novamente.
        UPDATE auth.users
        SET banned_until = NULL
        WHERE id = NEW.id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_set_updated_at()
CREATE OR REPLACE FUNCTION public.fn_set_updated_at()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$function$;

-- fn_soft_delete_abonos()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_abonos()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    UPDATE public.abonos
    SET deleted_at = NOW(),
        updated_at  = NOW(),
        updated_by  = COALESCE(auth.uid(), OLD.updated_by, OLD.created_by)
    WHERE id = OLD.id;
    RETURN NULL;
END;
$function$;

-- fn_soft_delete_alocacoes_alunos()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_alocacoes_alunos()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    UPDATE public.alocacoes_alunos
    SET deleted_at = NOW(),
        updated_at  = NOW(),
        updated_by  = COALESCE(auth.uid(), OLD.updated_by, OLD.created_by)
    WHERE id = OLD.id;
    RETURN NULL; -- cancela o hard DELETE
END;
$function$;

-- fn_soft_delete_frequencia()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_frequencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    -- BUG-DESIGN-002: auth.uid() retorna NULL em contextos sem JWT
    -- (ex: service_role, jobs pg_cron, testes diretos via SQL Editor).
    -- COALESCE garante fallback para quem last atualizou o registro.
    UPDATE public.frequencias
    SET
        deleted_at = NOW(),
        updated_by = COALESCE(auth.uid(), OLD.updated_by),
        updated_at = NOW()
    WHERE id = OLD.id;

    INSERT INTO public.frequencias_historico_status
        (frequencia_id, status_anterior, status_novo,
         alterado_por, alterado_em, referencia_tipo)
    VALUES
        (OLD.id, OLD.status, OLD.status,
         COALESCE(auth.uid(), OLD.updated_by, OLD.created_by),
         NOW(), 'soft_delete');

    RETURN NULL;
END;
$function$;

-- fn_soft_delete_professor_turmas()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_professor_turmas()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    UPDATE public.professor_turmas
    SET deleted_at = NOW(),
        updated_at  = NOW(),
        updated_by  = COALESCE(auth.uid(), OLD.updated_by, OLD.created_by)
    WHERE id = OLD.id;
    RETURN NULL;
END;
$function$;

-- fn_soft_delete_ratificacoes()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_ratificacoes()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    UPDATE public.ratificacoes
    SET deleted_at = NOW(),
        updated_at  = NOW(),
        updated_by  = COALESCE(auth.uid(), OLD.updated_by, OLD.created_by)
    WHERE id = OLD.id;
    RETURN NULL;
END;
$function$;

-- fn_soft_delete_supervisor_campos()
CREATE OR REPLACE FUNCTION public.fn_soft_delete_supervisor_campos()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    UPDATE public.supervisor_campos
    SET deleted_at = NOW(),
        updated_at  = NOW(),
        updated_by  = COALESCE(auth.uid(), OLD.updated_by, OLD.created_by)
    WHERE id = OLD.id;
    RETURN NULL;
END;
$function$;

-- fn_supervisores_por_campo(uuid,date,date)
CREATE OR REPLACE FUNCTION public.fn_supervisores_por_campo(p_campo_id uuid, p_data_inicio date DEFAULT CURRENT_DATE, p_data_fim date DEFAULT CURRENT_DATE)
 RETURNS TABLE(supervisor_id uuid, supervisor_nome character varying)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
    SELECT
        u.id, u.nome
    FROM public.supervisor_campos sc
    JOIN public.usuarios u ON u.id = sc.supervisor_id
    WHERE sc.campo_id      = p_campo_id
      AND sc.deleted_at    IS NULL
      AND sc.data_inicio   <= p_data_fim
      AND (sc.data_fim IS NULL OR sc.data_fim >= p_data_inicio)
      AND u.ativo = true AND u.deleted_at IS NULL
      AND public.auth_get_perfil_jwt() IN ('professor', 'coordenacao');
$function$;

-- fn_sync_campo_geom()
CREATE OR REPLACE FUNCTION public.fn_sync_campo_geom()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    NEW.geom = ST_MakePoint(NEW.longitude, NEW.latitude)::geography;
    RETURN NEW;
END;
$function$;

-- fn_transferir_aluno(uuid,uuid,uuid,date)
CREATE OR REPLACE FUNCTION public.fn_transferir_aluno(p_aluno_id uuid, p_novo_campo_id uuid, p_novo_turno_id uuid, p_data_transferencia date DEFAULT CURRENT_DATE)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_nova_alocacao_id uuid;
    v_qtd_campos_ativos integer;
BEGIN
    IF public.auth_get_perfil() IS DISTINCT FROM 'coordenacao'::perfil_ator_enum THEN
        RAISE EXCEPTION 'apenas_coordenacao'
            USING DETAIL = 'Transferência de campus é exclusiva do Ator 4.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.campos_estagio
        WHERE id = p_novo_campo_id AND ativo = true AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'campo_destino_invalido'
            USING DETAIL = 'Campo de destino não existe ou está inativo.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.turnos
        WHERE id = p_novo_turno_id AND campo_id = p_novo_campo_id
          AND ativo = true AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'turno_destino_invalido'
            USING DETAIL = 'Turno de destino não existe, está inativo ou '
                           'não pertence ao campo informado.';
    END IF;

    -- Fecha TODAS as alocações abertas do aluno (todos os turnos do
    -- campo antigo) — transferência é troca completa de campus.
    UPDATE public.alocacoes_alunos
    SET deleted_at = NOW(),
        data_fim   = COALESCE(data_fim, p_data_transferencia),
        updated_by = auth.uid(),
        updated_at = NOW()
    WHERE aluno_id    = p_aluno_id
      AND deleted_at  IS NULL
      AND data_inicio <= p_data_transferencia
      AND (data_fim IS NULL OR data_fim >= p_data_transferencia);

    INSERT INTO public.alocacoes_alunos
        (aluno_id, campo_id, turno_id, data_inicio, created_by)
    VALUES
        (p_aluno_id, p_novo_campo_id, p_novo_turno_id,
         p_data_transferencia, auth.uid())
    RETURNING id INTO v_nova_alocacao_id;

    -- FIX: conta CAMPOS distintos, não linhas — múltiplos turnos no
    -- mesmo campo não é violação.
    SELECT COUNT(DISTINCT campo_id) INTO v_qtd_campos_ativos
    FROM public.alocacoes_alunos
    WHERE aluno_id    = p_aluno_id
      AND deleted_at  IS NULL
      AND data_inicio <= CURRENT_DATE
      AND (data_fim IS NULL OR data_fim >= CURRENT_DATE);

    IF v_qtd_campos_ativos > 1 THEN
        RAISE EXCEPTION 'alocacao_em_multiplos_campos'
            USING DETAIL = format(
                'Aluno %s ficaria com alocações ativas em %s campos '
                'diferentes simultaneamente. Transferência abortada.',
                p_aluno_id, v_qtd_campos_ativos
            );
    END IF;

    RETURN v_nova_alocacao_id;
END;
$function$;

-- fn_valida_alocacao_unica_ativa()
CREATE OR REPLACE FUNCTION public.fn_valida_alocacao_unica_ativa()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
    v_precisa_validar BOOLEAN := false;
BEGIN
    IF NEW.deleted_at IS NULL AND NEW.data_fim IS NULL THEN
        IF TG_OP = 'INSERT' THEN
            v_precisa_validar := true;
        ELSIF TG_OP = 'UPDATE' THEN
            IF OLD.data_fim IS NOT NULL OR OLD.deleted_at IS NOT NULL
               OR OLD.campo_id IS DISTINCT FROM NEW.campo_id THEN
                v_precisa_validar := true;
            END IF;
        END IF;

        IF v_precisa_validar THEN
            -- REVISADO: a regra de negócio real (confirmada pelo PO/BA
            -- após a primeira versão) é "não pode estar em dois CAMPOS
            -- diferentes simultaneamente" — múltiplos turnos no MESMO
            -- campo (manhã/noite/plantão) são um cenário válido do
            -- internato, não um erro. Bloqueia por campo_id diferente,
            -- não pela mera existência de outra linha aberta.
            IF EXISTS (
                SELECT 1 FROM public.alocacoes_alunos
                WHERE aluno_id   = NEW.aluno_id
                  AND deleted_at IS NULL
                  AND data_fim   IS NULL
                  AND campo_id  != NEW.campo_id
                  AND id != NEW.id
            ) THEN
                RAISE EXCEPTION 'alocacao_ativa_em_outro_campo'
                    USING DETAIL = format(
                        'Aluno %s já possui alocação ativa em campo '
                        'diferente. Múltiplos turnos no mesmo campo são '
                        'permitidos; campos simultâneos diferentes não.',
                        NEW.aluno_id
                    );
            END IF;
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_cpf(text)
CREATE OR REPLACE FUNCTION public.fn_valida_cpf(p_cpf text)
 RETURNS boolean
 LANGUAGE plpgsql
 IMMUTABLE
 SET search_path TO 'public'
AS $function$
DECLARE
    v_cpf       TEXT := regexp_replace(p_cpf, '[^0-9]', '', 'g');
    v_soma      INTEGER;
    v_resto     INTEGER;
    v_dig1      INTEGER;
    v_dig2      INTEGER;
    i           INTEGER;
BEGIN
    IF LENGTH(v_cpf) != 11 THEN
        RETURN false;
    END IF;

    -- Rejeita sequências repetidas (000..., 111..., etc.) — inválidas
    -- pelo algoritmo mas passariam nos dígitos verificadores.
    IF v_cpf ~ '^(\d)\1{10}$' THEN
        RETURN false;
    END IF;

    -- Primeiro dígito verificador
    v_soma := 0;
    FOR i IN 1..9 LOOP
        v_soma := v_soma + (SUBSTRING(v_cpf, i, 1)::INTEGER * (11 - i));
    END LOOP;
    v_resto := (v_soma * 10) % 11;
    IF v_resto = 10 THEN v_resto := 0; END IF;
    v_dig1 := v_resto;
    IF v_dig1 != SUBSTRING(v_cpf, 10, 1)::INTEGER THEN
        RETURN false;
    END IF;

    -- Segundo dígito verificador
    v_soma := 0;
    FOR i IN 1..10 LOOP
        v_soma := v_soma + (SUBSTRING(v_cpf, i, 1)::INTEGER * (12 - i));
    END LOOP;
    v_resto := (v_soma * 10) % 11;
    IF v_resto = 10 THEN v_resto := 0; END IF;
    v_dig2 := v_resto;
    IF v_dig2 != SUBSTRING(v_cpf, 11, 1)::INTEGER THEN
        RETURN false;
    END IF;

    RETURN true;
END;
$function$;

-- fn_valida_hard_delete_usuario()
CREATE OR REPLACE FUNCTION public.fn_valida_hard_delete_usuario()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_tem_historico BOOLEAN;
BEGIN
    SELECT EXISTS (
        SELECT 1 FROM public.frequencias        WHERE aluno_id = OLD.id
        UNION ALL
        SELECT 1 FROM public.atividades         WHERE aluno_id = OLD.id
        UNION ALL
        SELECT 1 FROM public.avaliacoes         WHERE aluno_id = OLD.id OR avaliador_id = OLD.id
        UNION ALL
        SELECT 1 FROM public.abonos             WHERE abonado_por = OLD.id
        UNION ALL
        SELECT 1 FROM public.ratificacoes       WHERE ratificado_por = OLD.id
        UNION ALL
        SELECT 1 FROM public.supervisor_campos  WHERE supervisor_id = OLD.id
        UNION ALL
        SELECT 1 FROM public.professor_turmas   WHERE professor_id = OLD.id
        UNION ALL
        SELECT 1 FROM public.alocacoes_alunos   WHERE aluno_id = OLD.id
    ) INTO v_tem_historico;

    IF v_tem_historico THEN
        -- Converte silenciosamente em soft delete (mesmo padrão das
        -- demais tabelas do sistema desde o Sprint 2/3).
        UPDATE public.usuarios
        SET deleted_at = NOW(),
            ativo      = false,
            updated_by = COALESCE(auth.uid(), OLD.updated_by),
            updated_at = NOW()
        WHERE id = OLD.id;
        RETURN NULL; -- cancela o hard DELETE
    END IF;

    -- Sem histórico: permite o hard delete real.
    RETURN OLD;
END;
$function$;

-- fn_valida_insert_usuarios()
CREATE OR REPLACE FUNCTION public.fn_valida_insert_usuarios()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.perfil = 'coordenacao' THEN
        RAISE EXCEPTION
            'SCI: criação de Ator 4 (coordenação) não é permitida via '
            'aplicação — é atribuição institucional da UECE.';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_janela_turno()
CREATE OR REPLACE FUNCTION public.fn_valida_janela_turno()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
    v_hora_inicio          TIME;
    v_hora_fim             TIME;
    v_atravessa_meia_noite BOOLEAN;
    v_hora_atual           TIME;
    v_dia_semana           SMALLINT;
    v_turno_existe         BOOLEAN;
    v_valido               BOOLEAN := false;
BEGIN
    SELECT EXISTS(SELECT 1 FROM public.turnos WHERE id = NEW.turno_id) INTO v_turno_existe;
    IF NOT v_turno_existe THEN
        RAISE EXCEPTION
            'SCI: Turno não encontrado para turno_id = %. '
            'Verifique a integridade da alocação.',
            NEW.turno_id;
    END IF;

    v_dia_semana := EXTRACT(DOW FROM (NEW.timestamp_servidor AT TIME ZONE 'America/Fortaleza'))::SMALLINT;

    SELECT th.hora_inicio, th.hora_fim, th.atravessa_meia_noite
    INTO v_hora_inicio, v_hora_fim, v_atravessa_meia_noite
    FROM public.turnos_horarios th
    WHERE th.turno_id = NEW.turno_id
      AND th.dia_semana = v_dia_semana
      AND th.deleted_at IS NULL;

    IF NOT FOUND THEN
        RAISE EXCEPTION
            'SCI: Turno não opera no dia da semana atual (dia=%, '
            '0=domingo..6=sábado). turno_id = %.',
            v_dia_semana, NEW.turno_id;
    END IF;

    v_hora_atual := (NEW.timestamp_servidor AT TIME ZONE 'America/Fortaleza')::TIME;

    IF v_atravessa_meia_noite THEN
        IF v_hora_atual >= v_hora_inicio OR v_hora_atual <= v_hora_fim THEN
            v_valido := true;
        END IF;
    ELSE
        IF v_hora_atual >= v_hora_inicio AND v_hora_atual <= v_hora_fim THEN
            v_valido := true;
        END IF;
    END IF;

    IF NOT v_valido THEN
        RAISE EXCEPTION
            'SCI: Check-in fora da janela permitida para o turno. '
            'Horário atual (Fortaleza): % | Janela: % – %',
            v_hora_atual, v_hora_inicio, v_hora_fim;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_limite_diario_atividades()
CREATE OR REPLACE FUNCTION public.fn_valida_limite_diario_atividades()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
    v_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count
    FROM public.atividades
    WHERE aluno_id      = NEW.aluno_id
      AND data_registro = NEW.data_registro
      AND deleted_at    IS NULL;

    IF v_count >= 10 THEN
        RAISE EXCEPTION 'limite_diario_atingido'
            USING DETAIL = format(
                'O aluno já registrou 10 atividades em %s. '
                'Limite diário atingido.',
                NEW.data_registro
            );
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_abonador()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_abonador()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_perfil perfil_ator_enum;
BEGIN
    SELECT perfil INTO v_perfil FROM public.usuarios WHERE id = NEW.abonado_por;
    IF v_perfil NOT IN ('supervisor', 'professor') THEN
        RAISE EXCEPTION
            'SCI: abonos.abonado_por deve ter perfil ''supervisor'' ou ''professor''. '
            'Perfil encontrado: %', v_perfil;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_aluno()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_aluno()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF (SELECT perfil FROM public.usuarios WHERE id = NEW.aluno_id) != 'aluno' THEN
        RAISE EXCEPTION
            'SCI: alocacoes_alunos.aluno_id deve ter perfil ''aluno''. ID: %',
            NEW.aluno_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil_aluno      perfil_ator_enum;
    v_perfil_avaliador  perfil_ator_enum;
BEGIN
    SELECT perfil INTO v_perfil_aluno
    FROM public.usuarios WHERE id = NEW.aluno_id;

    IF v_perfil_aluno != 'aluno' THEN
        RAISE EXCEPTION
            'SCI: avaliacoes.aluno_id deve ter perfil ''aluno''. ID: %',
            NEW.aluno_id;
    END IF;

    SELECT perfil INTO v_perfil_avaliador
    FROM public.usuarios WHERE id = NEW.avaliador_id;

    IF NEW.tipo IN ('setorial', 'autoavaliacao') THEN
        IF NEW.avaliador_id != NEW.aluno_id THEN
            RAISE EXCEPTION
                'SCI: avaliacoes tipo ''%'' exige avaliador_id = aluno_id. '
                'avaliador_id: % | aluno_id: %',
                NEW.tipo, NEW.avaliador_id, NEW.aluno_id;
        END IF;
    ELSIF NEW.tipo = 'do_interno' THEN
        IF v_perfil_avaliador NOT IN ('supervisor', 'professor') THEN
            RAISE EXCEPTION
                'SCI: avaliacoes tipo ''do_interno'' exige avaliador com '
                'perfil ''supervisor'' ou ''professor''. Perfil encontrado: %',
                v_perfil_avaliador;
        END IF;
        IF NEW.avaliador_id = NEW.aluno_id THEN
            RAISE EXCEPTION
                'SCI: avaliacoes tipo ''do_interno'' não pode ter '
                'avaliador_id = aluno_id.';
        END IF;
    END IF;

    -- alocacao_id deve pertencer ao aluno_id informado
    IF NOT EXISTS (
        SELECT 1 FROM public.alocacoes_alunos
        WHERE id = NEW.alocacao_id AND aluno_id = NEW.aluno_id
    ) THEN
        RAISE EXCEPTION
            'SCI: alocacao_id (%) não pertence ao aluno_id (%) informado.',
            NEW.alocacao_id, NEW.aluno_id;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_professor()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_professor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF (SELECT perfil FROM public.usuarios WHERE id = NEW.professor_id) != 'professor'
    THEN
        RAISE EXCEPTION
            'SCI: professor_turmas.professor_id deve ter perfil ''professor''. ID: %',
            NEW.professor_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_ratificador()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_ratificador()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE v_perfil perfil_ator_enum;
BEGIN
    SELECT perfil INTO v_perfil FROM public.usuarios WHERE id = NEW.ratificado_por;
    IF v_perfil NOT IN ('professor', 'coordenacao') THEN
        RAISE EXCEPTION
            'SCI: ratificacoes.ratificado_por deve ter perfil ''professor'' ou ''coordenacao''. '
            'Perfil encontrado: %', v_perfil;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_registrador_atividade()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_registrador_atividade()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    -- IS DISTINCT FROM: se aluno_id não existe ou não é 'aluno', levanta exception
    -- SECURITY DEFINER garante que o SELECT em usuarios não é filtrado por RLS
    IF (SELECT perfil FROM public.usuarios WHERE id = NEW.aluno_id)
       IS DISTINCT FROM 'aluno'::perfil_ator_enum
    THEN
        RAISE EXCEPTION
            'SCI: atividades.aluno_id deve ter perfil ''aluno''. ID: %',
            NEW.aluno_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_supervisor()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_supervisor()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF (SELECT perfil FROM public.usuarios WHERE id = NEW.supervisor_id) != 'supervisor' THEN
        RAISE EXCEPTION
            'SCI: supervisor_campos.supervisor_id deve ter perfil ''supervisor''. ID: %',
            NEW.supervisor_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_transicao_frequencia()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_transicao_frequencia()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
DECLARE
    v_perfil perfil_ator_enum;
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    v_perfil := auth_get_perfil();

    -- Ratificação (abonado_pend_ratificacao -> ratificado/rejeitado):
    -- exclusiva coordenação desde o Sprint 10.
    IF OLD.status = 'abonado_pend_ratificacao'
       AND NEW.status IN ('ratificado', 'rejeitado')
    THEN
        IF v_perfil != 'coordenacao' THEN
            RAISE EXCEPTION 'SCI: apenas coordenação ratifica frequência. Perfil: %', v_perfil;
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_perfil_visita()
CREATE OR REPLACE FUNCTION public.fn_valida_perfil_visita()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.usuarios
        WHERE id = NEW.professor_id AND perfil = 'professor'
          AND ativo = true AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION 'SCI: visitas_tecnicas.professor_id deve ter perfil professor ativo.';
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.professor_turmas pt
        WHERE pt.professor_id = NEW.professor_id AND pt.campo_id = NEW.campo_id
          AND pt.deleted_at IS NULL
          AND pt.data_inicio <= CURRENT_DATE
          AND (pt.data_fim IS NULL OR pt.data_fim >= CURRENT_DATE)
    ) THEN
        RAISE EXCEPTION 'SCI: professor não está vinculado a este campo via professor_turmas.';
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_raio_gps()
CREATE OR REPLACE FUNCTION public.fn_valida_raio_gps()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_campo_geom  GEOGRAPHY;
    v_raio        INTEGER;
    v_dist        DECIMAL(8,2);
BEGIN
    IF NEW.gps_disponivel = true
       AND NEW.lat_registro IS NOT NULL
       AND NEW.lng_registro IS NOT NULL
    THEN
        SELECT ce.geom, ce.raio_metros
        INTO v_campo_geom, v_raio
        FROM public.alocacoes_alunos aa
        JOIN public.campos_estagio ce ON ce.id = aa.campo_id
        WHERE aa.id = NEW.alocacao_id;

        IF v_raio IS NULL OR v_campo_geom IS NULL THEN
            RETURN NEW;
        END IF;

        v_dist := ST_Distance(
            ST_MakePoint(NEW.lng_registro, NEW.lat_registro)::geography,
            v_campo_geom
        )::DECIMAL(8,2);

        NEW.distancia_metros := v_dist;

        IF NOT ST_DWithin(
            ST_MakePoint(NEW.lng_registro, NEW.lat_registro)::geography,
            v_campo_geom,
            v_raio
        ) THEN
            RAISE EXCEPTION 'fora_do_campo'
                USING DETAIL = format(
                    'Distância ao campo: %sm. Raio permitido: %sm.',
                    round(v_dist, 1), v_raio
                );
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_raio_gps_saida()
CREATE OR REPLACE FUNCTION public.fn_valida_raio_gps_saida()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'topology'
AS $function$
DECLARE
    v_campo_geom GEOGRAPHY;
    v_raio       INTEGER;
    v_dist       DECIMAL(8,2);
BEGIN
    IF NEW.timestamp_saida_servidor IS NOT NULL
       AND OLD.timestamp_saida_servidor IS NULL
       AND NEW.gps_saida_disponivel = true
       AND NEW.lat_saida IS NOT NULL
       AND NEW.lng_saida IS NOT NULL
    THEN
        SELECT ce.geom, ce.raio_metros
        INTO v_campo_geom, v_raio
        FROM public.alocacoes_alunos aa
        JOIN public.campos_estagio ce ON ce.id = aa.campo_id
        WHERE aa.id = NEW.alocacao_id;

        IF v_raio IS NULL OR v_campo_geom IS NULL THEN
            RETURN NEW;
        END IF;

        v_dist := ST_Distance(
            ST_MakePoint(NEW.lng_saida, NEW.lat_saida)::geography,
            v_campo_geom
        )::DECIMAL(8,2);

        NEW.distancia_saida_metros := v_dist;

        IF NOT ST_DWithin(
            ST_MakePoint(NEW.lng_saida, NEW.lat_saida)::geography,
            v_campo_geom,
            v_raio
        ) THEN
            RAISE EXCEPTION 'saida_fora_do_campo'
                USING DETAIL = format(
                    'Distância ao campo na saída: %sm. Raio permitido: %sm.',
                    round(v_dist, 1), v_raio
                );
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_raio_gps_visita()
CREATE OR REPLACE FUNCTION public.fn_valida_raio_gps_visita()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
DECLARE
    v_resultado RECORD;
BEGIN
    IF NEW.gps_disponivel = true AND NEW.lat IS NOT NULL AND NEW.lng IS NOT NULL THEN
        SELECT * INTO v_resultado
        FROM public.fn_calcula_distancia_campo(NEW.campo_id, NEW.lat, NEW.lng);

        NEW.distancia_metros := v_resultado.distancia_metros;

        IF v_resultado.dentro_do_raio IS NOT NULL AND NOT v_resultado.dentro_do_raio THEN
            RAISE EXCEPTION 'visita_fora_do_campo'
                USING DETAIL = format(
                    'Distância ao campo: %sm. Raio permitido: %sm.',
                    round(v_resultado.distancia_metros, 1), v_resultado.raio_metros
                );
        END IF;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_remetente_participante()
CREATE OR REPLACE FUNCTION public.fn_valida_remetente_participante()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.conversas c
        WHERE c.id = NEW.conversa_id
          AND (c.participante_1_id = NEW.remetente_id OR c.participante_2_id = NEW.remetente_id)
    ) THEN
        RAISE EXCEPTION 'SCI: remetente não é participante desta conversa.';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_transicao_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_valida_transicao_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.avaliacoes_transicoes_permitidas
        WHERE status_atual   = OLD.status
          AND status_proximo = NEW.status
    ) THEN
        RAISE EXCEPTION
            'SCI: transição de status inválida em avaliacoes: [%] → [%]. '
            'Consulte avaliacoes_transicoes_permitidas.',
            OLD.status, NEW.status;
    END IF;

    IF NEW.status = 'submetida' THEN
        IF NEW.nota_geral IS NULL
           OR NEW.pontos_positivos IS NULL
           OR NEW.pontos_melhoria IS NULL
        THEN
            RAISE EXCEPTION
                'SCI: submissão exige nota_geral, pontos_positivos e '
                'pontos_melhoria preenchidos.';
        END IF;
    END IF;

    IF NEW.status = 'rascunho' AND OLD.status = 'submetida' THEN
        IF NEW.comentario_validacao IS NULL
           OR LENGTH(TRIM(NEW.comentario_validacao)) < 20
        THEN
            RAISE EXCEPTION
                'SCI: devolução exige comentario_validacao com no '
                'mínimo 20 caracteres.';
        END IF;
    END IF;

    INSERT INTO public.avaliacoes_historico_status
        (avaliacao_id, status_anterior, status_novo, alterado_por, alterado_em,
         referencia_tipo)
    VALUES
        (NEW.id, OLD.status, NEW.status,
         COALESCE(auth.uid(), NEW.updated_by, NEW.created_by), NOW(),
         CASE WHEN NEW.status = 'rascunho' AND OLD.status = 'submetida'
              THEN 'devolucao' ELSE NULL END);

    RETURN NEW;
END;
$function$;

-- fn_valida_transicao_status()
CREATE OR REPLACE FUNCTION public.fn_valida_transicao_status()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM public.transicoes_status_permitidas
        WHERE status_atual   = OLD.status
          AND status_proximo = NEW.status
    ) THEN
        RAISE EXCEPTION
            'SCI: transição de status inválida em frequencias: [%] → [%]. '
            'Consulte transicoes_status_permitidas.',
            OLD.status, NEW.status;
    END IF;

    INSERT INTO public.frequencias_historico_status
        (frequencia_id, status_anterior, status_novo, alterado_por, alterado_em)
    VALUES
        (NEW.id, OLD.status, NEW.status,
         COALESCE(NEW.updated_by, NEW.created_by), NOW());

    RETURN NEW;
END;
$function$;

-- fn_valida_transicao_visita()
CREATE OR REPLACE FUNCTION public.fn_valida_transicao_visita()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF OLD.status = NEW.status THEN
        RETURN NEW;
    END IF;

    IF OLD.status != 'pendente_validacao' THEN
        RAISE EXCEPTION
            'SCI: visita já % é imutável (id=%). Transição % -> % bloqueada.',
            OLD.status, OLD.id, OLD.status, NEW.status;
    END IF;

    IF NEW.status NOT IN ('validada', 'rejeitada') THEN
        RAISE EXCEPTION
            'SCI: transição de status inválida em visitas_tecnicas: % -> %',
            OLD.status, NEW.status;
    END IF;

    IF NEW.status = 'rejeitada'
       AND (NEW.justificativa_rejeicao IS NULL OR LENGTH(TRIM(NEW.justificativa_rejeicao)) < 20)
    THEN
        RAISE EXCEPTION
            'SCI: rejeição de visita exige justificativa de pelo menos 20 caracteres.';
    END IF;

    RETURN NEW;
END;
$function$;

-- fn_valida_turno_alocacao()
CREATE OR REPLACE FUNCTION public.fn_valida_turno_alocacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.alocacoes_alunos
        WHERE id = NEW.alocacao_id AND turno_id = NEW.turno_id
    ) THEN
        RAISE EXCEPTION
            'SCI: frequencias.turno_id (%) não corresponde ao turno da alocacao_id (%).',
            NEW.turno_id, NEW.alocacao_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_turno_campo_alocacao()
CREATE OR REPLACE FUNCTION public.fn_valida_turno_campo_alocacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM public.turnos
        WHERE id       = NEW.turno_id
          AND campo_id = NEW.campo_id
          AND deleted_at IS NULL
    ) THEN
        RAISE EXCEPTION
            'SCI: turno_id (%) não pertence ao campo_id (%) na alocação.',
            NEW.turno_id, NEW.campo_id;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_unicidade_avaliacao()
CREATE OR REPLACE FUNCTION public.fn_valida_unicidade_avaliacao()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public'
AS $function$
BEGIN
    IF EXISTS (
        SELECT 1 FROM public.avaliacoes
        WHERE alocacao_id        = NEW.alocacao_id
          AND tipo               = NEW.tipo
          AND periodo_referencia = NEW.periodo_referencia
          AND avaliador_id       = NEW.avaliador_id
          AND deleted_at         IS NULL
          AND id                 != COALESCE(NEW.id, gen_random_uuid())
    ) THEN
        RAISE EXCEPTION
            'SCI: você já possui uma avaliação do tipo ''%'' para esta '
            'alocação no período de referência %. Apenas uma por '
            'avaliador, por período, é permitida.',
            NEW.tipo, NEW.periodo_referencia;
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_update_conflitos()
CREATE OR REPLACE FUNCTION public.fn_valida_update_conflitos()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.aluno_id  IS DISTINCT FROM OLD.aluno_id
    OR NEW.campo_id   IS DISTINCT FROM OLD.campo_id
    OR NEW.descricao  IS DISTINCT FROM OLD.descricao
    OR NEW.data_fato  IS DISTINCT FROM OLD.data_fato THEN
        RAISE EXCEPTION 'SCI: conflito não pode ser editado após o registro.';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_update_mensagens()
CREATE OR REPLACE FUNCTION public.fn_valida_update_mensagens()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.conteudo     IS DISTINCT FROM OLD.conteudo
    OR NEW.remetente_id IS DISTINCT FROM OLD.remetente_id
    OR NEW.conversa_id  IS DISTINCT FROM OLD.conversa_id
    OR NEW.created_at   IS DISTINCT FROM OLD.created_at
    THEN
        RAISE EXCEPTION 'SCI: mensagem é imutável — apenas o status de leitura pode ser alterado.';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_update_sugestoes()
CREATE OR REPLACE FUNCTION public.fn_valida_update_sugestoes()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.texto IS DISTINCT FROM OLD.texto
    OR NEW.autor_id IS DISTINCT FROM OLD.autor_id THEN
        RAISE EXCEPTION 'SCI: sugestão não pode ser editada após o envio.';
    END IF;
    RETURN NEW;
END;
$function$;

-- fn_valida_update_usuarios()
CREATE OR REPLACE FUNCTION public.fn_valida_update_usuarios()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO 'public'
AS $function$
BEGIN
    IF NEW.cpf IS DISTINCT FROM OLD.cpf THEN
        RAISE EXCEPTION
            'SCI: CPF é imutável após a criação (usuario id=%).', OLD.id;
    END IF;

    IF NEW.perfil IS DISTINCT FROM OLD.perfil THEN
        RAISE EXCEPTION
            'SCI: perfil é imutável após a criação (usuario id=%). '
            'Mudança de papel exige novo cadastro.', OLD.id;
    END IF;

    -- Ator 4 não desativa a si mesmo
    IF auth.uid() = OLD.id AND NEW.ativo = false AND OLD.ativo = true THEN
        RAISE EXCEPTION
            'SCI: usuário não pode desativar a si mesmo.';
    END IF;

    -- ativo e deleted_at movem juntos (desativação = soft delete)
    IF NEW.ativo = false AND OLD.ativo = true THEN
        NEW.deleted_at := NOW();
    ELSIF NEW.ativo = true AND OLD.ativo = false THEN
        NEW.deleted_at := NULL;
    END IF;

    -- NOVO (Sprint 5): aluno em self-update só altera campos de aceite.
    IF auth.uid() = OLD.id AND OLD.perfil = 'aluno' THEN
        IF NEW.nome       IS DISTINCT FROM OLD.nome
        OR NEW.email       IS DISTINCT FROM OLD.email
        OR NEW.ativo        IS DISTINCT FROM OLD.ativo
        OR NEW.tentativas_login IS DISTINCT FROM OLD.tentativas_login
        OR NEW.bloqueado_ate IS DISTINCT FROM OLD.bloqueado_ate
        THEN
            RAISE EXCEPTION
                'SCI: aluno só pode atualizar data_aceite_termos e '
                'versao_termos_aceita em self-update.';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$;

-- -----------------------------------------------------------------------------
-- TRIGGERS (76)
-- -----------------------------------------------------------------------------
CREATE TRIGGER trg_abonos_updated_at BEFORE UPDATE ON abonos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_soft_delete_abonos BEFORE DELETE ON abonos FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_abonos();
CREATE TRIGGER trg_valida_perfil_abonador BEFORE INSERT ON abonos FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_abonador();
CREATE TRIGGER trg_alocacoes_updated_at BEFORE UPDATE ON alocacoes_alunos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_soft_delete_alocacoes_alunos BEFORE DELETE ON alocacoes_alunos FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_alocacoes_alunos();
CREATE TRIGGER trg_valida_alocacao_unica_ativa BEFORE INSERT OR UPDATE ON alocacoes_alunos FOR EACH ROW EXECUTE FUNCTION fn_valida_alocacao_unica_ativa();
CREATE TRIGGER trg_valida_perfil_aluno BEFORE INSERT OR UPDATE OF aluno_id ON alocacoes_alunos FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_aluno();
CREATE TRIGGER trg_valida_turno_campo_alocacao BEFORE INSERT OR UPDATE ON alocacoes_alunos FOR EACH ROW EXECUTE FUNCTION fn_valida_turno_campo_alocacao();
CREATE TRIGGER trg_atividades_updated_at BEFORE UPDATE ON atividades FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_limite_diario_atividades BEFORE INSERT ON atividades FOR EACH ROW EXECUTE FUNCTION fn_valida_limite_diario_atividades();
CREATE TRIGGER trg_valida_perfil_registrador_atividade BEFORE INSERT OR UPDATE OF aluno_id ON atividades FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_registrador_atividade();
CREATE TRIGGER trg_avaliacoes_a_imutavel BEFORE DELETE OR UPDATE ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_avaliacoes_bloqueia_aprovada();
CREATE TRIGGER trg_avaliacoes_b_transicao BEFORE UPDATE OF status ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_valida_transicao_avaliacao();
CREATE TRIGGER trg_avaliacoes_c_restricao_colunas BEFORE UPDATE ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_restricao_colunas_avaliacao();
CREATE TRIGGER trg_avaliacoes_c_restringe_coordenacao BEFORE UPDATE ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_avaliacoes_restringe_coordenacao();
CREATE TRIGGER trg_avaliacoes_d_restringe_comentario BEFORE UPDATE ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_avaliacoes_restringe_comentario_validacao();
CREATE TRIGGER trg_avaliacoes_updated_at BEFORE UPDATE ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_notifica_avaliacao AFTER UPDATE OF status ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_notifica_avaliacao();
CREATE TRIGGER trg_registra_status_inicial_avaliacao AFTER INSERT ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_registra_status_inicial_avaliacao();
CREATE TRIGGER trg_valida_perfil_avaliacao BEFORE INSERT OR UPDATE OF aluno_id, avaliador_id, tipo, alocacao_id ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_avaliacao();
CREATE TRIGGER trg_valida_unicidade_avaliacao BEFORE INSERT ON avaliacoes FOR EACH ROW EXECUTE FUNCTION fn_valida_unicidade_avaliacao();
CREATE TRIGGER trg_campos_updated_at BEFORE UPDATE ON campos_estagio FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_sync_campo_geom BEFORE INSERT OR UPDATE OF latitude, longitude ON campos_estagio FOR EACH ROW EXECUTE FUNCTION fn_sync_campo_geom();
CREATE TRIGGER trg_comentarios_atividade_updated_at BEFORE UPDATE ON comentarios_atividade FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_configuracoes_updated_at BEFORE UPDATE ON configuracoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_conflitos_updated_at BEFORE UPDATE ON conflitos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_valida_update_conflitos BEFORE UPDATE ON conflitos FOR EACH ROW EXECUTE FUNCTION fn_valida_update_conflitos();
CREATE TRIGGER trg_conversas_updated_at BEFORE UPDATE ON conversas FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_normaliza_participantes_conversa BEFORE INSERT ON conversas FOR EACH ROW EXECUTE FUNCTION fn_normaliza_participantes_conversa();
CREATE TRIGGER trg_docs_abono_updated_at BEFORE UPDATE ON documentos_abono FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_avaliar_confianca_gps BEFORE INSERT OR UPDATE OF gps_disponivel, mock_location_detectado, velocidade_ms, gps_saida_disponivel, mock_location_saida_detectado, velocidade_saida_ms ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_avaliar_confianca_gps();
CREATE TRIGGER trg_frequencias_updated_at BEFORE UPDATE ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_processar_ausencia_banco_horas AFTER INSERT ON frequencias FOR EACH ROW WHEN (new.status = 'ausente'::status_frequencia_enum) EXECUTE FUNCTION fn_processar_ausencia_banco_horas();
CREATE TRIGGER trg_processar_checkout_banco_horas AFTER UPDATE OF timestamp_saida_servidor ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_processar_checkout_banco_horas();
CREATE TRIGGER trg_registra_status_inicial AFTER INSERT ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_registra_status_inicial();
CREATE TRIGGER trg_soft_delete_frequencias BEFORE DELETE ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_frequencia();
CREATE TRIGGER trg_valida_janela_turno BEFORE INSERT ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_janela_turno();
CREATE TRIGGER trg_valida_perfil_transicao_frequencia BEFORE UPDATE OF status ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_transicao_frequencia();
CREATE TRIGGER trg_valida_raio_gps BEFORE INSERT ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_raio_gps();
CREATE TRIGGER trg_valida_raio_gps_saida BEFORE UPDATE OF timestamp_saida_servidor ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_raio_gps_saida();
CREATE TRIGGER trg_valida_transicao_status BEFORE UPDATE OF status ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_transicao_status();
CREATE TRIGGER trg_valida_turno_alocacao BEFORE INSERT OR UPDATE OF turno_id, alocacao_id ON frequencias FOR EACH ROW EXECUTE FUNCTION fn_valida_turno_alocacao();
CREATE TRIGGER trg_legislacoes_updated_at BEFORE UPDATE ON legislacoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_lista_atividades_updated_at BEFORE UPDATE ON lista_atividades_padrao FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_mensagens_updated_at BEFORE UPDATE ON mensagens FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_notifica_nova_mensagem AFTER INSERT ON mensagens FOR EACH ROW EXECUTE FUNCTION fn_notifica_nova_mensagem();
CREATE TRIGGER trg_valida_remetente_participante BEFORE INSERT ON mensagens FOR EACH ROW EXECUTE FUNCTION fn_valida_remetente_participante();
CREATE TRIGGER trg_valida_update_mensagens BEFORE UPDATE ON mensagens FOR EACH ROW EXECUTE FUNCTION fn_valida_update_mensagens();
CREATE TRIGGER trg_notificacoes_updated_at BEFORE UPDATE ON notificacoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_professor_turmas_updated_at BEFORE UPDATE ON professor_turmas FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_soft_delete_professor_turmas BEFORE DELETE ON professor_turmas FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_professor_turmas();
CREATE TRIGGER trg_valida_perfil_professor BEFORE INSERT OR UPDATE OF professor_id ON professor_turmas FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_professor();
CREATE TRIGGER trg_ratificacoes_updated_at BEFORE UPDATE ON ratificacoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_soft_delete_ratificacoes BEFORE DELETE ON ratificacoes FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_ratificacoes();
CREATE TRIGGER trg_valida_perfil_ratificador BEFORE INSERT ON ratificacoes FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_ratificador();
CREATE TRIGGER trg_rejeicoes_updated_at BEFORE UPDATE ON rejeicoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_sessoes_updated_at BEFORE UPDATE ON sessoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_sugestoes_updated_at BEFORE UPDATE ON sugestoes FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_valida_update_sugestoes BEFORE UPDATE ON sugestoes FOR EACH ROW EXECUTE FUNCTION fn_valida_update_sugestoes();
CREATE TRIGGER trg_soft_delete_supervisor_campos BEFORE DELETE ON supervisor_campos FOR EACH ROW EXECUTE FUNCTION fn_soft_delete_supervisor_campos();
CREATE TRIGGER trg_supervisor_campos_updated_at BEFORE UPDATE ON supervisor_campos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_valida_perfil_supervisor BEFORE INSERT OR UPDATE OF supervisor_id ON supervisor_campos FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_supervisor();
CREATE TRIGGER trg_desativa_outros_termos AFTER INSERT OR UPDATE OF ativo ON termos FOR EACH ROW WHEN (new.ativo = true) EXECUTE FUNCTION fn_desativa_outros_termos();
CREATE TRIGGER trg_termos_updated_at BEFORE UPDATE ON termos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_turnos_updated_at BEFORE UPDATE ON turnos FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_turnos_horarios_updated_at BEFORE UPDATE ON turnos_horarios FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_revoga_sessoes_ao_desativar AFTER UPDATE OF ativo ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_revoga_sessoes_ao_desativar();
CREATE TRIGGER trg_usuarios_updated_at BEFORE UPDATE ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_valida_hard_delete_usuario BEFORE DELETE ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_valida_hard_delete_usuario();
CREATE TRIGGER trg_valida_insert_usuarios BEFORE INSERT ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_valida_insert_usuarios();
CREATE TRIGGER trg_valida_update_usuarios BEFORE UPDATE ON usuarios FOR EACH ROW EXECUTE FUNCTION fn_valida_update_usuarios();
CREATE TRIGGER trg_avaliar_confianca_gps_visita BEFORE INSERT ON visitas_tecnicas FOR EACH ROW EXECUTE FUNCTION fn_avaliar_confianca_gps_visita();
CREATE TRIGGER trg_valida_perfil_visita BEFORE INSERT ON visitas_tecnicas FOR EACH ROW EXECUTE FUNCTION fn_valida_perfil_visita();
CREATE TRIGGER trg_valida_raio_gps_visita BEFORE INSERT ON visitas_tecnicas FOR EACH ROW EXECUTE FUNCTION fn_valida_raio_gps_visita();
CREATE TRIGGER trg_valida_transicao_visita BEFORE UPDATE OF status ON visitas_tecnicas FOR EACH ROW EXECUTE FUNCTION fn_valida_transicao_visita();
CREATE TRIGGER trg_visitas_updated_at BEFORE UPDATE ON visitas_tecnicas FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- -----------------------------------------------------------------------------
-- ROW LEVEL SECURITY (32 tabelas) & POLÍTICAS (91)
-- -----------------------------------------------------------------------------
ALTER TABLE public."abonos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."alocacoes_alunos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."atividades" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."avaliacoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."avaliacoes_historico_status" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."avaliacoes_transicoes_permitidas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."banco_horas_aluno" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."banco_horas_lancamentos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."campos_estagio" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."comentarios_atividade" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."configuracoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."conflitos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."conversas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."documentos_abono" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."frequencias" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."frequencias_historico_status" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."legislacoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."lista_atividades_padrao" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."mensagens" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."notificacoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."professor_turmas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."ratificacoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."rejeicoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."sessoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."sugestoes" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."supervisor_campos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."termos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."transicoes_status_permitidas" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."turnos" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."turnos_horarios" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."usuarios" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."visitas_tecnicas" ENABLE ROW LEVEL SECURITY;

CREATE POLICY "abonos: insert" ON public."abonos" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = ANY (ARRAY['supervisor'::perfil_ator_enum, 'professor'::perfil_ator_enum])) AND (abonado_por = auth.uid()) AND ((auth_get_perfil() = 'professor'::perfil_ator_enum) OR ((auth_get_perfil() = 'supervisor'::perfil_ator_enum) AND (EXISTS ( SELECT 1
   FROM (frequencias f
     JOIN alocacoes_alunos al ON ((al.id = f.alocacao_id)))
  WHERE ((f.id = abonos.frequencia_id) AND auth_supervisiona_campo(al.campo_id))))))));
CREATE POLICY "abonos: select" ON public."abonos" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM frequencias f
  WHERE ((f.id = abonos.frequencia_id) AND (f.aluno_id = auth.uid()))))) OR (auth_get_perfil_jwt() = ANY (ARRAY['supervisor'::text, 'professor'::text, 'coordenacao'::text]))));
CREATE POLICY "alocacoes: insert" ON public."alocacoes_alunos" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "alocacoes: select" ON public."alocacoes_alunos" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid()) AND (deleted_at IS NULL)) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND auth_supervisiona_campo(campo_id) AND (deleted_at IS NULL)) OR (auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text]))));
CREATE POLICY "alocacoes: update" ON public."alocacoes_alunos" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "atividades: insert" ON public."atividades" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'aluno'::perfil_ator_enum) AND (aluno_id = auth.uid()) AND (status = 'pendente_validacao'::status_atividade_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = atividades.alocacao_id) AND (al.aluno_id = auth.uid()) AND (al.deleted_at IS NULL) AND (al.data_inicio <= CURRENT_DATE) AND ((al.data_fim IS NULL) OR (al.data_fim >= CURRENT_DATE)))))));
CREATE POLICY "atividades: select" ON public."atividades" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid()) AND (deleted_at IS NULL)) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = atividades.alocacao_id) AND auth_supervisiona_campo(al.campo_id))))) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = atividades.alocacao_id) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "atividades: update prof coord" ON public."atividades" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "atividades: update supervisor" ON public."atividades" AS PERMISSIVE FOR UPDATE TO public USING (((auth_get_perfil() = 'supervisor'::perfil_ator_enum) AND (status = 'pendente_validacao'::status_atividade_enum) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = atividades.alocacao_id) AND auth_supervisiona_campo(al.campo_id)))))) WITH CHECK ((status = ANY (ARRAY['validado'::status_atividade_enum, 'rejeitado'::status_atividade_enum])));
CREATE POLICY "avaliacoes: insert aluno" ON public."avaliacoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'aluno'::perfil_ator_enum) AND (aluno_id = auth.uid()) AND (avaliador_id = auth.uid()) AND (tipo = ANY (ARRAY['setorial'::tipo_avaliacao_enum, 'autoavaliacao'::tipo_avaliacao_enum])) AND (status = 'rascunho'::status_avaliacao_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = avaliacoes.alocacao_id) AND (al.aluno_id = auth.uid()) AND (al.deleted_at IS NULL) AND (al.data_inicio <= CURRENT_DATE) AND ((al.data_fim IS NULL) OR (al.data_fim >= CURRENT_DATE)))))));
CREATE POLICY "avaliacoes: insert sup prof" ON public."avaliacoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = ANY (ARRAY['supervisor'::perfil_ator_enum, 'professor'::perfil_ator_enum])) AND (avaliador_id = auth.uid()) AND (tipo = 'do_interno'::tipo_avaliacao_enum) AND (status = 'rascunho'::status_avaliacao_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = avaliacoes.alocacao_id) AND (al.aluno_id = avaliacoes.aluno_id) AND (al.deleted_at IS NULL)))) AND ((auth_get_perfil() = 'professor'::perfil_ator_enum) OR ((auth_get_perfil() = 'supervisor'::perfil_ator_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = avaliacoes.alocacao_id) AND auth_supervisiona_campo(al.campo_id))))))));
CREATE POLICY "avaliacoes: select" ON public."avaliacoes" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid()) AND (deleted_at IS NULL) AND ((tipo = ANY (ARRAY['setorial'::tipo_avaliacao_enum, 'autoavaliacao'::tipo_avaliacao_enum])) OR ((tipo = 'do_interno'::tipo_avaliacao_enum) AND (status = 'aprovada'::status_avaliacao_enum)))) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (deleted_at IS NULL) AND (tipo <> 'autoavaliacao'::tipo_avaliacao_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = avaliacoes.alocacao_id) AND auth_supervisiona_campo(al.campo_id))))) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = avaliacoes.alocacao_id) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "avaliacoes: update aluno" ON public."avaliacoes" AS PERMISSIVE FOR UPDATE TO public USING (((auth_get_perfil() = 'aluno'::perfil_ator_enum) AND (aluno_id = auth.uid()) AND (avaliador_id = auth.uid()) AND (deleted_at IS NULL))) WITH CHECK (((tipo = ANY (ARRAY['setorial'::tipo_avaliacao_enum, 'autoavaliacao'::tipo_avaliacao_enum])) AND (aluno_id = auth.uid()) AND (avaliador_id = auth.uid())));
CREATE POLICY "avaliacoes: update coordenacao" ON public."avaliacoes" AS PERMISSIVE FOR UPDATE TO public USING (((auth_get_perfil() = 'coordenacao'::perfil_ator_enum) AND (deleted_at IS NULL))) WITH CHECK ((status = ANY (ARRAY['validada'::status_avaliacao_enum, 'aprovada'::status_avaliacao_enum, 'rascunho'::status_avaliacao_enum])));
CREATE POLICY "avaliacoes: update sup prof" ON public."avaliacoes" AS PERMISSIVE FOR UPDATE TO public USING (((auth_get_perfil() = ANY (ARRAY['supervisor'::perfil_ator_enum, 'professor'::perfil_ator_enum])) AND (avaliador_id = auth.uid()) AND (status = 'rascunho'::status_avaliacao_enum) AND (deleted_at IS NULL))) WITH CHECK (((tipo = 'do_interno'::tipo_avaliacao_enum) AND (avaliador_id = auth.uid()) AND (status = ANY (ARRAY['rascunho'::status_avaliacao_enum, 'submetida'::status_avaliacao_enum]))));
CREATE POLICY "historico_avaliacoes: select" ON public."avaliacoes_historico_status" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM avaliacoes a
  WHERE ((a.id = avaliacoes_historico_status.avaliacao_id) AND (a.aluno_id = auth.uid()) AND ((a.tipo = ANY (ARRAY['setorial'::tipo_avaliacao_enum, 'autoavaliacao'::tipo_avaliacao_enum])) OR (a.status = ANY (ARRAY['validada'::status_avaliacao_enum, 'aprovada'::status_avaliacao_enum]))))))) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (EXISTS ( SELECT 1
   FROM (avaliacoes a
     JOIN alocacoes_alunos al ON ((al.id = a.alocacao_id)))
  WHERE ((a.id = avaliacoes_historico_status.avaliacao_id) AND (a.tipo <> 'autoavaliacao'::tipo_avaliacao_enum) AND auth_supervisiona_campo(al.campo_id))))) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (EXISTS ( SELECT 1
   FROM (avaliacoes a
     JOIN alocacoes_alunos al ON ((al.id = a.alocacao_id)))
  WHERE ((a.id = avaliacoes_historico_status.avaliacao_id) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "transicoes_avaliacoes: select" ON public."avaliacoes_transicoes_permitidas" AS PERMISSIVE FOR SELECT TO public USING ((auth.uid() IS NOT NULL));
CREATE POLICY "banco_horas_aluno: select" ON public."banco_horas_aluno" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid())) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.aluno_id = banco_horas_aluno.aluno_id) AND (al.deleted_at IS NULL) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "banco_horas_lancamentos: select" ON public."banco_horas_lancamentos" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid())) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.aluno_id = banco_horas_lancamentos.aluno_id) AND (al.deleted_at IS NULL) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "campos: delete" ON public."campos_estagio" AS PERMISSIVE FOR DELETE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "campos: insert" ON public."campos_estagio" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "campos: select" ON public."campos_estagio" AS PERMISSIVE FOR SELECT TO public USING ((((deleted_at IS NULL) AND (ativo = true)) OR (auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text]))));
CREATE POLICY "campos: update" ON public."campos_estagio" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "comentarios: insert aluno" ON public."comentarios_atividade" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'aluno'::perfil_ator_enum) AND (autor_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM atividades a
  WHERE ((a.id = comentarios_atividade.atividade_id) AND (a.aluno_id = auth.uid()) AND (a.status = 'validado'::status_atividade_enum) AND (a.deleted_at IS NULL))))));
CREATE POLICY "comentarios: insert sup prof coord" ON public."comentarios_atividade" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = ANY (ARRAY['supervisor'::perfil_ator_enum, 'professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])) AND (autor_id = auth.uid())));
CREATE POLICY "comentarios: select" ON public."comentarios_atividade" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM atividades a
  WHERE ((a.id = comentarios_atividade.atividade_id) AND (a.aluno_id = auth.uid()))))) OR (auth_get_perfil_jwt() = ANY (ARRAY['supervisor'::text, 'professor'::text, 'coordenacao'::text]))));
CREATE POLICY "config: insert" ON public."configuracoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "config: select" ON public."configuracoes" AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() IS NOT NULL) AND (deleted_at IS NULL)));
CREATE POLICY "config: update" ON public."configuracoes" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "conflitos: insert" ON public."conflitos" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "conflitos: select coordenacao" ON public."conflitos" AS PERMISSIVE FOR SELECT TO public USING ((auth_get_perfil_jwt() = 'coordenacao'::text));
CREATE POLICY "conflitos: select professor escopado" ON public."conflitos" AS PERMISSIVE FOR SELECT TO public USING (((auth_get_perfil_jwt() = 'professor'::text) AND auth_professor_do_campo(campo_id)));
CREATE POLICY "conflitos: update" ON public."conflitos" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "conversas: insert" ON public."conversas" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((((participante_1_id = auth.uid()) OR (participante_2_id = auth.uid())) AND fn_pode_conversar(participante_1_id, participante_2_id)));
CREATE POLICY "conversas: select" ON public."conversas" AS PERMISSIVE FOR SELECT TO public USING (((participante_1_id = auth.uid()) OR (participante_2_id = auth.uid())));
CREATE POLICY "docs_abono: insert" ON public."documentos_abono" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = ANY (ARRAY['supervisor'::perfil_ator_enum, 'professor'::perfil_ator_enum])));
CREATE POLICY "docs_abono: select" ON public."documentos_abono" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'supervisor'::text) AND (EXISTS ( SELECT 1
   FROM ((abonos ab
     JOIN frequencias f ON ((f.id = ab.frequencia_id)))
     JOIN alocacoes_alunos al ON ((al.id = f.alocacao_id)))
  WHERE ((ab.id = documentos_abono.abono_id) AND auth_supervisiona_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text]))));
CREATE POLICY "freq: insert" ON public."frequencias" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'aluno'::perfil_ator_enum) AND (aluno_id = auth.uid()) AND (status = 'pendente_validacao'::status_frequencia_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = frequencias.alocacao_id) AND (al.aluno_id = auth.uid()) AND (al.deleted_at IS NULL) AND (al.data_inicio <= CURRENT_DATE) AND ((al.data_fim IS NULL) OR (al.data_fim >= CURRENT_DATE)))))));
CREATE POLICY "freq: select" ON public."frequencias" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (aluno_id = auth.uid()) AND (deleted_at IS NULL)) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = frequencias.alocacao_id) AND auth_supervisiona_campo(al.campo_id))))) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (deleted_at IS NULL) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = frequencias.alocacao_id) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "freq: update prof coord" ON public."frequencias" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "freq: update supervisor" ON public."frequencias" AS PERMISSIVE FOR UPDATE TO public USING (((auth_get_perfil() = 'supervisor'::perfil_ator_enum) AND (EXISTS ( SELECT 1
   FROM alocacoes_alunos al
  WHERE ((al.id = frequencias.alocacao_id) AND auth_supervisiona_campo(al.campo_id))))));
CREATE POLICY "historico: select" ON public."frequencias_historico_status" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM frequencias f
  WHERE ((f.id = frequencias_historico_status.frequencia_id) AND (f.aluno_id = auth.uid()))))) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (EXISTS ( SELECT 1
   FROM (frequencias f
     JOIN alocacoes_alunos al ON ((al.id = f.alocacao_id)))
  WHERE ((f.id = frequencias_historico_status.frequencia_id) AND auth_supervisiona_campo(al.campo_id))))) OR ((auth_get_perfil_jwt() = 'professor'::text) AND (EXISTS ( SELECT 1
   FROM (frequencias f
     JOIN alocacoes_alunos al ON ((al.id = f.alocacao_id)))
  WHERE ((f.id = frequencias_historico_status.frequencia_id) AND auth_professor_do_campo(al.campo_id))))) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "legislacoes: insert" ON public."legislacoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "legislacoes: select ativas" ON public."legislacoes" AS PERMISSIVE FOR SELECT TO public USING (((ativo = true) AND (deleted_at IS NULL)));
CREATE POLICY "legislacoes: select prof coord completo" ON public."legislacoes" AS PERMISSIVE FOR SELECT TO public USING ((auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text])));
CREATE POLICY "legislacoes: update" ON public."legislacoes" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "lista_ativ: insert" ON public."lista_atividades_padrao" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "lista_ativ: select" ON public."lista_atividades_padrao" AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() IS NOT NULL) AND (deleted_at IS NULL)));
CREATE POLICY "lista_ativ: update" ON public."lista_atividades_padrao" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "mensagens: insert" ON public."mensagens" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((remetente_id = auth.uid()) AND (EXISTS ( SELECT 1
   FROM conversas c
  WHERE ((c.id = mensagens.conversa_id) AND ((c.participante_1_id = auth.uid()) OR (c.participante_2_id = auth.uid())))))));
CREATE POLICY "mensagens: select" ON public."mensagens" AS PERMISSIVE FOR SELECT TO public USING ((EXISTS ( SELECT 1
   FROM conversas c
  WHERE ((c.id = mensagens.conversa_id) AND ((c.participante_1_id = auth.uid()) OR (c.participante_2_id = auth.uid()))))));
CREATE POLICY "mensagens: update" ON public."mensagens" AS PERMISSIVE FOR UPDATE TO public USING (((remetente_id <> auth.uid()) AND (EXISTS ( SELECT 1
   FROM conversas c
  WHERE ((c.id = mensagens.conversa_id) AND ((c.participante_1_id = auth.uid()) OR (c.participante_2_id = auth.uid())))))));
CREATE POLICY "notificacoes: delete" ON public."notificacoes" AS PERMISSIVE FOR DELETE TO public USING ((destinatario_id = auth.uid()));
CREATE POLICY "notificacoes: select" ON public."notificacoes" AS PERMISSIVE FOR SELECT TO public USING (((destinatario_id = auth.uid()) AND (deleted_at IS NULL)));
CREATE POLICY "notificacoes: update" ON public."notificacoes" AS PERMISSIVE FOR UPDATE TO public USING (((destinatario_id = auth.uid()) AND (deleted_at IS NULL))) WITH CHECK ((destinatario_id = auth.uid()));
CREATE POLICY "professor_turmas: insert" ON public."professor_turmas" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "professor_turmas: insert coordenacao" ON public."professor_turmas" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "professor_turmas: select" ON public."professor_turmas" AS PERMISSIVE FOR SELECT TO public USING (((professor_id = auth.uid()) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "professor_turmas: select coordenacao" ON public."professor_turmas" AS PERMISSIVE FOR SELECT TO public USING ((auth_get_perfil_jwt() = 'coordenacao'::text));
CREATE POLICY "professor_turmas: select professor" ON public."professor_turmas" AS PERMISSIVE FOR SELECT TO public USING (((professor_id = auth.uid()) AND (deleted_at IS NULL)));
CREATE POLICY "professor_turmas: update" ON public."professor_turmas" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "professor_turmas: update coordenacao" ON public."professor_turmas" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "ratificacoes: insert" ON public."ratificacoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'coordenacao'::perfil_ator_enum) AND auth_aal2_ou_ator_menor() AND (ratificado_por = auth.uid())));
CREATE POLICY "ratificacoes: select" ON public."ratificacoes" AS PERMISSIVE FOR SELECT TO public USING (((auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text])) OR ((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM frequencias f
  WHERE ((f.id = ratificacoes.frequencia_id) AND (f.aluno_id = auth.uid()))))) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (EXISTS ( SELECT 1
   FROM (frequencias f
     JOIN alocacoes_alunos al ON ((al.id = f.alocacao_id)))
  WHERE ((f.id = ratificacoes.frequencia_id) AND auth_supervisiona_campo(al.campo_id)))))));
CREATE POLICY "rejeicoes: insert prof coord" ON public."rejeicoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])) AND (etapa = 'ratificacao'::etapa_rejeicao_enum)));
CREATE POLICY "rejeicoes: insert supervisor" ON public."rejeicoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'supervisor'::perfil_ator_enum) AND (etapa = 'validacao'::etapa_rejeicao_enum)));
CREATE POLICY "rejeicoes: select" ON public."rejeicoes" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'aluno'::text) AND (EXISTS ( SELECT 1
   FROM frequencias f
  WHERE ((f.id = rejeicoes.frequencia_id) AND (f.aluno_id = auth.uid()))))) OR (auth_get_perfil_jwt() = ANY (ARRAY['supervisor'::text, 'professor'::text, 'coordenacao'::text]))));
CREATE POLICY "sessoes: select self" ON public."sessoes" AS PERMISSIVE FOR SELECT TO public USING ((usuario_id = auth.uid()));
CREATE POLICY "sugestoes: insert" ON public."sugestoes" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((autor_id = auth.uid()));
CREATE POLICY "sugestoes: select" ON public."sugestoes" AS PERMISSIVE FOR SELECT TO public USING ((((autor_id = auth.uid()) AND (deleted_at IS NULL)) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "sugestoes: update" ON public."sugestoes" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "supervisor_campos: insert" ON public."supervisor_campos" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "supervisor_campos: select" ON public."supervisor_campos" AS PERMISSIVE FOR SELECT TO public USING (((supervisor_id = auth.uid()) OR (auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text]))));
CREATE POLICY "supervisor_campos: update" ON public."supervisor_campos" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "termos: insert" ON public."termos" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "termos: select" ON public."termos" AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() IS NOT NULL) AND (deleted_at IS NULL)));
CREATE POLICY "termos: update" ON public."termos" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = ANY (ARRAY['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])));
CREATE POLICY "transicoes: select authenticated" ON public."transicoes_status_permitidas" AS PERMISSIVE FOR SELECT TO public USING ((auth.uid() IS NOT NULL));
CREATE POLICY "turnos: insert" ON public."turnos" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "turnos: select" ON public."turnos" AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() IS NOT NULL) AND (deleted_at IS NULL)));
CREATE POLICY "turnos: update" ON public."turnos" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "turnos_horarios: insert" ON public."turnos_horarios" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "turnos_horarios: select" ON public."turnos_horarios" AS PERMISSIVE FOR SELECT TO public USING (((auth.uid() IS NOT NULL) AND (deleted_at IS NULL)));
CREATE POLICY "turnos_horarios: update" ON public."turnos_horarios" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "usuarios: delete" ON public."usuarios" AS PERMISSIVE FOR DELETE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "usuarios: insert" ON public."usuarios" AS PERMISSIVE FOR INSERT TO public WITH CHECK ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
CREATE POLICY "usuarios: select" ON public."usuarios" AS PERMISSIVE FOR SELECT TO public USING (((id = auth.uid()) OR (auth_get_perfil_jwt() = ANY (ARRAY['professor'::text, 'coordenacao'::text])) OR ((auth_get_perfil_jwt() = 'supervisor'::text) AND (EXISTS ( SELECT 1
   FROM (alocacoes_alunos al
     JOIN supervisor_campos sc ON ((sc.campo_id = al.campo_id)))
  WHERE ((al.aluno_id = usuarios.id) AND (sc.supervisor_id = auth.uid()) AND (sc.deleted_at IS NULL) AND (al.deleted_at IS NULL)))))));
CREATE POLICY "usuarios: update" ON public."usuarios" AS PERMISSIVE FOR UPDATE TO public USING (((id = auth.uid()) OR (auth_get_perfil() = 'coordenacao'::perfil_ator_enum)));
CREATE POLICY "visitas: insert" ON public."visitas_tecnicas" AS PERMISSIVE FOR INSERT TO public WITH CHECK (((auth_get_perfil() = 'professor'::perfil_ator_enum) AND (professor_id = auth.uid()) AND (status = 'pendente_validacao'::status_visita_enum)));
CREATE POLICY "visitas: select" ON public."visitas_tecnicas" AS PERMISSIVE FOR SELECT TO public USING ((((auth_get_perfil_jwt() = 'professor'::text) AND (professor_id = auth.uid())) OR (auth_get_perfil_jwt() = 'coordenacao'::text)));
CREATE POLICY "visitas: update" ON public."visitas_tecnicas" AS PERMISSIVE FOR UPDATE TO public USING ((auth_get_perfil() = 'coordenacao'::perfil_ator_enum));
