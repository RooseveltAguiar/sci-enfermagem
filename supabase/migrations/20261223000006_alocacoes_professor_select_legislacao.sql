-- SCI · Pacote 06 · 2ª rodada do roteiro (22/12)
-- R2-03: professor via alocações de qualquer campo. Agora só dos campos onde tem vínculo ativo.
-- R2-01: upload em documentos-legislacao com upsert exige SELECT em storage.objects.

begin;

drop policy if exists "alocacoes: select" on public.alocacoes_alunos;
create policy "alocacoes: select" on public.alocacoes_alunos
  for select to authenticated
  using (
    (auth_get_perfil_jwt() = 'aluno' and aluno_id = auth.uid() and deleted_at is null)
    or (auth_get_perfil_jwt() = 'supervisor' and auth_supervisiona_campo(campo_id) and deleted_at is null)
    or (auth_get_perfil_jwt() = 'professor' and auth_professor_do_campo(campo_id))
    or (auth_get_perfil_jwt() = 'coordenacao')
  );

drop policy if exists "documentos-legislacao: select" on storage.objects;
create policy "documentos-legislacao: select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'documentos-legislacao'
    and auth_get_perfil() = any (array['professor'::perfil_ator_enum, 'coordenacao'::perfil_ator_enum])
  );

commit;
