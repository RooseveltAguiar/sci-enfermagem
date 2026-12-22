import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/avaliacao_model.dart';

class AvaliacaoRepository {
  final SupabaseClient _supabase;

  AvaliacaoRepository(this._supabase);

  Future<List<AvaliacaoModel>> listar() async {
    final response = await _supabase
        .from('avaliacoes')
        .select()
        .isFilter('deleted_at', null)
        .order('periodo_referencia', ascending: false);
    final list = (response as List<dynamic>)
        .map((e) => AvaliacaoModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return list;
  }

  Future<AvaliacaoModel> salvarRascunho(Map<String, dynamic> data) async {
    String? userId;
    try {
      userId = _supabase.auth.currentUser?.id;
    } catch (_) {}

    userId ??= data['aluno_id'] as String?;
    userId ??= data['avaliador_id'] as String?;

    if (userId == null || userId.isEmpty) {
      throw Exception('Usuário não autenticado no Supabase.');
    }

    String alocacaoId = data['alocacao_id'] ?? '';
    if (alocacaoId.isEmpty || alocacaoId == '00000000-0000-0000-0000-000000000000') {
      try {
        final alocRes = await _supabase
            .from('alocacoes_alunos')
            .select('id')
            .eq('aluno_id', userId)
            .isFilter('deleted_at', null)
            .order('data_inicio', ascending: false)
            .limit(1)
            .maybeSingle();

        if (alocRes != null && alocRes['id'] != null) {
          alocacaoId = alocRes['id'] as String;
        }
      } catch (_) {}
    }

    if (alocacaoId.isEmpty || alocacaoId == '00000000-0000-0000-0000-000000000000') {
      try {
        final alocRes = await _supabase
            .from('alocacoes_alunos')
            .select('id')
            .isFilter('deleted_at', null)
            .limit(1)
            .maybeSingle();

        if (alocRes != null && alocRes['id'] != null) {
          alocacaoId = alocRes['id'] as String;
        }
      } catch (_) {}
    }

    final pontosPos = data['pontos_positivos'] as String?;
    final pontosMelh = data['pontos_melhoria'] as String?;
    final comLivre = data['comentario_livre'] as String?;

    final payload = <String, dynamic>{
      ...data,
      'aluno_id': data['aluno_id'] ?? userId,
      'avaliador_id': userId,
      'created_by': userId,
      'status': 'rascunho',
      'pontos_positivos': (pontosPos != null && pontosPos.trim().length >= 20) ? pontosPos.trim() : null,
      'pontos_melhoria': (pontosMelh != null && pontosMelh.trim().length >= 20) ? pontosMelh.trim() : null,
      'comentario_livre': (comLivre != null && comLivre.trim().isNotEmpty) ? comLivre.trim() : null,
    };

    if (alocacaoId.isNotEmpty && alocacaoId != '00000000-0000-0000-0000-000000000000') {
      payload['alocacao_id'] = alocacaoId;
    }

    final response = await _supabase
        .from('avaliacoes')
        .upsert(payload)
        .select()
        .single();
    return AvaliacaoModel.fromJson(response);
  }

  Future<void> excluirRascunho(String id) async {
    await _supabase.from('avaliacoes').update({
      'deleted_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> submeter(String id) async {
    String? userId;
    try {
      userId = _supabase.auth.currentUser?.id;
    } catch (_) {}

    await _supabase.from('avaliacoes').update({
      'status': 'submetida',
      'updated_at': DateTime.now().toIso8601String(),
      'updated_by': ?userId,
    }).eq('id', id);
  }

  Future<void> validar(String id, {String? comentario}) async {
    final payload = <String, dynamic>{
      'status': 'validada',
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (comentario != null && comentario.trim().isNotEmpty) {
      payload['comentario_validacao'] = comentario.trim();
    }
    await _supabase.from('avaliacoes').update(payload).eq('id', id);
  }

  Future<void> aprovar(String id, {String? comentario}) async {
    final payload = <String, dynamic>{
      'status': 'aprovada',
      'updated_at': DateTime.now().toIso8601String(),
    };
    if (comentario != null && comentario.trim().isNotEmpty) {
      payload['comentario_validacao'] = comentario.trim();
    }
    await _supabase.from('avaliacoes').update(payload).eq('id', id);
  }

  Future<void> devolver(String id, String comentario) async {
    if (comentario.trim().length < 20) {
      throw Exception('O comentário de devolução deve ter no mínimo 20 caracteres.');
    }
    await _supabase.from('avaliacoes').update({
      'status': 'rascunho',
      'comentario_validacao': comentario.trim(),
      'updated_at': DateTime.now().toIso8601String(),
    }).eq('id', id);
  }
}
