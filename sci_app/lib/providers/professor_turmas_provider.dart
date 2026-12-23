import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

class AlunoTurmaResumo {
  final String alunoId;
  final String nome;
  final String cpf;
  final String? turnoTipo;
  final String? campoNome;
  final String? campoId;

  AlunoTurmaResumo({
    required this.alunoId,
    required this.nome,
    required this.cpf,
    this.turnoTipo,
    this.campoNome,
    this.campoId,
  });
}

final alunosDoProfessorProvider = FutureProvider<List<AlunoTurmaResumo>>((ref) async {
  final supabase = ref.watch(supabaseClientProvider);
  final user = supabase.auth.currentUser;
  if (user == null) return [];

  final hoje = DateTime.now().toIso8601String().split('T').first;
  final response = await supabase
      .from('alocacoes_alunos')
      .select(
        'aluno_id, campo_id, data_inicio, data_fim, campos_estagio(id, nome), turnos(tipo), usuarios:aluno_id(nome, cpf)',
      )
      .isFilter('deleted_at', null)
      .lte('data_inicio', hoje)
      .or('data_fim.is.null,data_fim.gte.$hoje');

  final mapAlunos = <String, AlunoTurmaResumo>{};
  for (final item in response as List<dynamic>) {
    final aloc = Map<String, dynamic>.from(item as Map);
    final alunoId = aloc['aluno_id']?.toString();
    final usuario = aloc['usuarios'] is Map
        ? Map<String, dynamic>.from(aloc['usuarios'] as Map)
        : null;
    if (alunoId == null || alunoId.isEmpty || usuario == null) continue;

    final campo = aloc['campos_estagio'] is Map
        ? Map<String, dynamic>.from(aloc['campos_estagio'] as Map)
        : null;
    final turno = aloc['turnos'] is Map
        ? Map<String, dynamic>.from(aloc['turnos'] as Map)
        : null;

    mapAlunos[alunoId] = AlunoTurmaResumo(
      alunoId: alunoId,
      nome: usuario['nome']?.toString() ?? 'Aluno $alunoId',
      cpf: usuario['cpf']?.toString() ?? '',
      turnoTipo: turno?['tipo']?.toString(),
      campoNome: campo?['nome']?.toString(),
      campoId: campo?['id']?.toString() ?? aloc['campo_id']?.toString(),
    );
  }

  final list = mapAlunos.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
  return list;
});
