import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/repositories/usuarios_repository.dart';
import 'auth_provider.dart';

class ProfissionalOpcao {
  final String id;
  final String nome;
  final String perfil; // 'professor' ou 'supervisor'
  final String? email;

  const ProfissionalOpcao({
    required this.id,
    required this.nome,
    required this.perfil,
    this.email,
  });
}

class ResponsaveisCampo {
  final String? professorId;
  final String professorNome;
  final String? supervisorId;
  final String supervisorNome;

  const ResponsaveisCampo({
    this.professorId,
    required this.professorNome,
    this.supervisorId,
    required this.supervisorNome,
  });

  ResponsaveisCampo copyWith({
    String? professorId,
    String? professorNome,
    String? supervisorId,
    String? supervisorNome,
  }) {
    return ResponsaveisCampo(
      professorId: professorId ?? this.professorId,
      professorNome: professorNome ?? this.professorNome,
      supervisorId: supervisorId ?? this.supervisorId,
      supervisorNome: supervisorNome ?? this.supervisorNome,
    );
  }
}

// Cache local em memória por campoId para garantir atualização imediata mesmo em sessão demo
final responsaveisCampoLocalProvider =
    StateProvider<Map<String, ResponsaveisCampo>>((ref) => {});

class ResponsaveisCampoService {
  final Ref ref;
  ResponsaveisCampoService(this.ref);

  Future<List<ProfissionalOpcao>> listarProfissionaisPorPerfil(String perfil) async {
    final supabase = ref.read(supabaseClientProvider);
    final repo = UsuariosRepository(supabase);
    final resultado = <ProfissionalOpcao>[];
    final ids = <String>{};

    try {
      final usuarios = await repo.listarUsuariosPorPerfil(perfil);
      for (final u in usuarios) {
        if (!u.ativo || u.deletedAt != null) continue;
        if (u.id.isNotEmpty && u.nome.isNotEmpty && ids.add(u.id)) {
          resultado.add(ProfissionalOpcao(
            id: u.id,
            nome: u.nome,
            perfil: perfil,
            email: u.email,
          ));
        }
      }
    } catch (_) {}

    return resultado;
  }

  Future<ResponsaveisCampo> carregarResponsaveis(String campoId) async {
    final supabase = ref.read(supabaseClientProvider);
    final localMap = ref.read(responsaveisCampoLocalProvider);
    final local = localMap[campoId];

    String? profId = local?.professorId;
    String profNome = local?.professorNome ?? 'Não atribuído';
    String? supId = local?.supervisorId;
    String supNome = local?.supervisorNome ?? 'Não atribuído';

    // Fonte única: professor_turmas
    try {
      final profRows = await supabase
          .from('professor_turmas')
          .select('professor_id, data_inicio, data_fim, usuarios:professor_id(id, nome)')
          .eq('campo_id', campoId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(5);

      if ((profRows as List).isNotEmpty) {
        final row = profRows.firstWhere(
          (r) => r['data_fim'] == null,
          orElse: () => profRows.first,
        );
        final usr = row['usuarios'] as Map?;
        final pid = (row['professor_id'] ?? usr?['id'] ?? '').toString();
        final pnome = (usr?['nome'] ?? '').toString();
        if (pid.isNotEmpty) {
          profId = pid;
          if (pnome.isNotEmpty) {
            profNome = pnome;
          } else {
            final u = await supabase
                .from('usuarios')
                .select('nome')
                .eq('id', pid)
                .maybeSingle();
            if (u != null && u['nome'] != null) {
              profNome = u['nome'].toString();
            }
          }
        }
      }
    } catch (_) {}

    // Fonte única: supervisor_campos
    try {
      final supRows = await supabase
          .from('supervisor_campos')
          .select('supervisor_id, data_inicio, data_fim, usuarios:supervisor_id(id, nome)')
          .eq('campo_id', campoId)
          .isFilter('deleted_at', null)
          .order('created_at', ascending: false)
          .limit(5);

      if ((supRows as List).isNotEmpty) {
        final row = supRows.firstWhere(
          (r) => r['data_fim'] == null,
          orElse: () => supRows.first,
        );
        final usr = row['usuarios'] as Map?;
        final sid = (row['supervisor_id'] ?? usr?['id'] ?? '').toString();
        final snome = (usr?['nome'] ?? '').toString();
        if (sid.isNotEmpty) {
          supId = sid;
          if (snome.isNotEmpty) {
            supNome = snome;
          } else {
            final u = await supabase
                .from('usuarios')
                .select('nome')
                .eq('id', sid)
                .maybeSingle();
            if (u != null && u['nome'] != null) {
              supNome = u['nome'].toString();
            }
          }
        }
      }
    } catch (_) {}

    return ResponsaveisCampo(
      professorId: profId,
      professorNome: profNome,
      supervisorId: supId,
      supervisorNome: supNome,
    );
  }

  Future<void> salvarResponsaveis({
    required String campoId,
    String? professorId,
    String? professorNome,
    String? supervisorId,
    String? supervisorNome,
  }) async {
    final supabase = ref.read(supabaseClientProvider);
    final currentUserId = supabase.auth.currentUser?.id;
    if (currentUserId == null || currentUserId.isEmpty) {
      throw Exception('Sua sessão expirou. Entre novamente.');
    }
    final now = DateTime.now();
    final hojeStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    if (professorId != null && professorId.isNotEmpty) {
      await supabase
          .from('professor_turmas')
          .update({
            'data_fim': hojeStr,
            'deleted_at': now.toUtc().toIso8601String(),
            'updated_by': currentUserId,
          })
          .eq('campo_id', campoId)
          .isFilter('deleted_at', null);

      await supabase.from('professor_turmas').upsert(
        {
          'professor_id': professorId,
          'campo_id': campoId,
          'data_inicio': hojeStr,
          'data_fim': null,
          'deleted_at': null,
          'created_by': currentUserId,
          'updated_by': currentUserId,
        },
        onConflict: 'professor_id,campo_id,data_inicio',
      );
    }

    if (supervisorId != null && supervisorId.isNotEmpty) {
      await supabase
          .from('supervisor_campos')
          .update({
            'data_fim': hojeStr,
            'deleted_at': now.toUtc().toIso8601String(),
            'updated_by': currentUserId,
          })
          .eq('campo_id', campoId)
          .isFilter('deleted_at', null);

      await supabase.from('supervisor_campos').upsert(
        {
          'supervisor_id': supervisorId,
          'campo_id': campoId,
          'data_inicio': hojeStr,
          'data_fim': null,
          'deleted_at': null,
          'created_by': currentUserId,
          'updated_by': currentUserId,
        },
        onConflict: 'supervisor_id,campo_id,data_inicio',
      );
    }

    // Atualiza cache local somente após gravação confirmada no banco
    final atual = await carregarResponsaveis(campoId);
    final novo = atual.copyWith(
      professorId: professorId,
      professorNome: professorNome,
      supervisorId: supervisorId,
      supervisorNome: supervisorNome,
    );
    ref.read(responsaveisCampoLocalProvider.notifier).update((map) => {
          ...map,
          campoId: novo,
        });
    ref.invalidate(resumoCamposCoordProvider);
  }
}

final responsaveisCampoServiceProvider =
    Provider<ResponsaveisCampoService>((ref) => ResponsaveisCampoService(ref));

class CampoEstagio {
  final String id;
  final String nome;
  final String endereco;
  final bool ativo;
  final double raioMetros;
  final double lat;
  final double lng;

  CampoEstagio({
    required this.id,
    required this.nome,
    required this.endereco,
    required this.ativo,
    required this.raioMetros,
    required this.lat,
    required this.lng,
  });

  factory CampoEstagio.fromJson(Map<String, dynamic> json) {
    final rawLat = json['latitude'] ?? json['lat_centro'] ?? json['lat'];
    final rawLng = json['longitude'] ?? json['lng_centro'] ?? json['lng'];
    return CampoEstagio(
      id: (json['id'] ?? '').toString(),
      nome: (json['nome'] ?? 'Campo de Estágio').toString(),
      endereco: (json['endereco'] ?? '').toString(),
      ativo: json['ativo'] ?? true,
      raioMetros: json['raio_metros'] != null ? (json['raio_metros'] as num).toDouble() : 150.0,
      lat: rawLat != null ? (rawLat as num).toDouble() : 0.0,
      lng: rawLng != null ? (rawLng as num).toDouble() : 0.0,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CampoEstagio && runtimeType == other.runtimeType && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

class CamposNotifier extends StateNotifier<AsyncValue<List<CampoEstagio>>> {
  final Ref ref;

  CamposNotifier(this.ref) : super(const AsyncValue.loading());

  Future<void> loadCampos() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      if (supabase.auth.currentUser == null) {
        state = const AsyncValue.data([]);
        return;
      }
      final response = await supabase
          .from('campos_estagio')
          .select('*')
          .isFilter('deleted_at', null)
          .order('nome', ascending: true);

      final campos = (response as List).map((n) => CampoEstagio.fromJson(n)).toList();
      state = AsyncValue.data(campos);
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }

  Future<void> loadCamposDoAluno() async {
    state = const AsyncValue.loading();
    try {
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id;

      final Map<String, CampoEstagio> camposPorId = {};

      if (userId != null && userId.trim().isNotEmpty) {
        try {
          // Busca alocacoes_alunos do aluno (a tabela alocacoes_alunos usa deleted_at e data_fim, sem coluna 'ativo')
          final response = await supabase
              .from('alocacoes_alunos')
              .select('*, campos_estagio(*)')
              .eq('aluno_id', userId)
              .isFilter('deleted_at', null);

          for (final n in (response as List)) {
            final map = Map<String, dynamic>.from(n as Map);
            final ce = map['campos_estagio'];
            if (ce is Map) {
              final campo = CampoEstagio.fromJson(Map<String, dynamic>.from(ce));
              if (campo.id.isNotEmpty && campo.ativo) {
                camposPorId[campo.id] = campo;
              }
            }
          }
        } catch (_) {}
      }

      // Inclui também todos os campos de estágio ativos para permitir check-in em novos campos cadastrados
      try {
        final todosAtivos = await supabase
            .from('campos_estagio')
            .select('*')
            .eq('ativo', true)
            .isFilter('deleted_at', null)
            .order('nome', ascending: true);

        for (final item in (todosAtivos as List)) {
          final campo = CampoEstagio.fromJson(Map<String, dynamic>.from(item as Map));
          if (campo.id.isNotEmpty && campo.ativo) {
            camposPorId.putIfAbsent(campo.id, () => campo);
          }
        }
      } catch (_) {}

      state = AsyncValue.data(camposPorId.values.toList());
    } catch (e, stack) {
      state = AsyncValue.error(e, stack);
    }
  }
}

final camposProvider = StateNotifierProvider<CamposNotifier, AsyncValue<List<CampoEstagio>>>((ref) {
  final notifier = CamposNotifier(ref);
  notifier.loadCampos();
  return notifier;
});

// Provider especifico para os campos onde o aluno está alocado
final camposAlunoProvider = StateNotifierProvider<CamposNotifier, AsyncValue<List<CampoEstagio>>>((ref) {
  final notifier = CamposNotifier(ref);
  notifier.loadCamposDoAluno();
  return notifier;
});

class ResumoCampoCoord {
  final String professor;
  final String supervisor;
  final int totalAlunos;

  const ResumoCampoCoord({
    this.professor = 'Não atribuído',
    this.supervisor = 'Não atribuído',
    this.totalAlunos = 0,
  });
}

final resumoCamposCoordProvider =
    FutureProvider.autoDispose<Map<String, ResumoCampoCoord>>((ref) async {
  final supabase = ref.read(supabaseClientProvider);
  if (supabase.auth.currentUser == null) return const {};

  final hoje = DateTime.now().toIso8601String().split('T').first;
  final profPorCampo = <String, String>{};
  final supPorCampo = <String, String>{};
  final alunosPorCampo = <String, int>{};

  final profRows = await supabase
      .from('professor_turmas')
      .select('campo_id, usuarios:professor_id(nome)')
      .isFilter('deleted_at', null)
      .lte('data_inicio', hoje)
      .or('data_fim.is.null,data_fim.gte.$hoje');

  for (final raw in profRows as List) {
    final row = Map<String, dynamic>.from(raw as Map);
    final cid = row['campo_id']?.toString();
    final usr = row['usuarios'];
    final nome = usr is Map ? usr['nome']?.toString().trim() : null;
    if (cid != null && cid.isNotEmpty && nome != null && nome.isNotEmpty) {
      profPorCampo.putIfAbsent(cid, () => nome);
    }
  }

  final supRows = await supabase
      .from('supervisor_campos')
      .select('campo_id, usuarios:supervisor_id(nome)')
      .isFilter('deleted_at', null)
      .lte('data_inicio', hoje)
      .or('data_fim.is.null,data_fim.gte.$hoje');

  for (final raw in supRows as List) {
    final row = Map<String, dynamic>.from(raw as Map);
    final cid = row['campo_id']?.toString();
    final usr = row['usuarios'];
    final nome = usr is Map ? usr['nome']?.toString().trim() : null;
    if (cid != null && cid.isNotEmpty && nome != null && nome.isNotEmpty) {
      supPorCampo.putIfAbsent(cid, () => nome);
    }
  }

  final alocRows = await supabase
      .from('alocacoes_alunos')
      .select('campo_id')
      .isFilter('deleted_at', null)
      .lte('data_inicio', hoje)
      .or('data_fim.is.null,data_fim.gte.$hoje');

  for (final raw in alocRows as List) {
    final row = Map<String, dynamic>.from(raw as Map);
    final cid = row['campo_id']?.toString();
    if (cid != null && cid.isNotEmpty) {
      alunosPorCampo[cid] = (alunosPorCampo[cid] ?? 0) + 1;
    }
  }

  final todosIds = <String>{
    ...profPorCampo.keys,
    ...supPorCampo.keys,
    ...alunosPorCampo.keys,
  };

  return {
    for (final id in todosIds)
      id: ResumoCampoCoord(
        professor: profPorCampo[id] ?? 'Não atribuído',
        supervisor: supPorCampo[id] ?? 'Não atribuído',
        totalAlunos: alunosPorCampo[id] ?? 0,
      ),
  };
});
