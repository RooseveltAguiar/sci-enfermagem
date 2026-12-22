-- SCI · Pacote 05 · Achados do roteiro de 22/12
-- A-02: o app grava vínculo de professor e supervisor com upsert
-- on_conflict (pessoa, campo, data_inicio), mas as tabelas não têm essa
-- restrição única (erro 42P10 ao salvar o campo). Hoje: professor_turmas 0
-- linhas, supervisor_campos 1 linha, sem duplicatas.
ALTER TABLE public.professor_turmas
  ADD CONSTRAINT professor_turmas_prof_campo_inicio_key
  UNIQUE (professor_id, campo_id, data_inicio);

ALTER TABLE public.supervisor_campos
  ADD CONSTRAINT supervisor_campos_sup_campo_inicio_key
  UNIQUE (supervisor_id, campo_id, data_inicio);

-- A-04: o bucket documentos-legislacao não existia (upload dava 400 e o app
-- guardava o arquivo em base64 no banco). Legislação é norma pública: bucket
-- público para leitura (o app usa getPublicUrl); só professor e coordenação
-- enviam, trocam ou apagam. PDF/DOC/DOCX até 10 MB, como no formulário.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'documentos-legislacao', 'documentos-legislacao', true, 10485760,
  ARRAY['application/pdf', 'application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document']
)
ON CONFLICT (id) DO NOTHING;

CREATE POLICY "documentos-legislacao: insert" ON storage.objects
  FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'documentos-legislacao'
              AND public.auth_get_perfil() IN ('professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum));

CREATE POLICY "documentos-legislacao: update" ON storage.objects
  FOR UPDATE TO authenticated
  USING (bucket_id = 'documentos-legislacao'
         AND public.auth_get_perfil() IN ('professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum))
  WITH CHECK (bucket_id = 'documentos-legislacao'
              AND public.auth_get_perfil() IN ('professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum));

CREATE POLICY "documentos-legislacao: delete" ON storage.objects
  FOR DELETE TO authenticated
  USING (bucket_id = 'documentos-legislacao'
         AND public.auth_get_perfil() = 'coordenacao'::perfil_ator_enum);
