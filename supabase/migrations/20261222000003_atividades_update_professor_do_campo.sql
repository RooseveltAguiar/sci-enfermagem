-- SCI · Pacote 03 · Restringe UPDATE de atividades do professor ao próprio campo
-- Achado (2026-12-22): a policy "atividades: update prof coord" liberava UPDATE
-- para qualquer professor em qualquer atividade de qualquer campo, sem WITH CHECK.
-- Coordenação mantém acesso total; professor passa a alterar só atividades de
-- alunos alocados em campo onde ele tem vínculo ativo (auth_professor_do_campo).

DROP POLICY IF EXISTS "atividades: update prof coord" ON public.atividades;

CREATE POLICY "atividades: update coord" ON public.atividades
  FOR UPDATE TO authenticated
  USING (public.auth_get_perfil() = 'coordenacao'::perfil_ator_enum)
  WITH CHECK (public.auth_get_perfil() = 'coordenacao'::perfil_ator_enum);

CREATE POLICY "atividades: update professor do campo" ON public.atividades
  FOR UPDATE TO authenticated
  USING (
    public.auth_get_perfil() = 'professor'::perfil_ator_enum
    AND deleted_at IS NULL
    AND EXISTS (
      SELECT 1 FROM public.alocacoes_alunos al
      WHERE al.id = atividades.alocacao_id
        AND public.auth_professor_do_campo(al.campo_id)
    )
  )
  WITH CHECK (
    public.auth_get_perfil() = 'professor'::perfil_ator_enum
    AND EXISTS (
      SELECT 1 FROM public.alocacoes_alunos al
      WHERE al.id = atividades.alocacao_id
        AND public.auth_professor_do_campo(al.campo_id)
    )
  );
