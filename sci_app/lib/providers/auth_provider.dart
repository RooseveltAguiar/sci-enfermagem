import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/cpf_formatter.dart';
import 'abono_provider.dart';
import 'atividades_provider.dart';
import 'avaliacoes_provider.dart' hide pendentesValidacaoProvider;
import 'banco_horas_provider.dart';
import 'campos_provider.dart';
import 'configuracoes_provider.dart';
import 'conflitos_provider.dart';
import 'conversas_provider.dart';
import 'frequencia_provider.dart';
import 'legislacao_provider.dart';
import 'mensagens_provider.dart';
import 'notificacoes_provider.dart';
import 'professor_turmas_provider.dart';
import 'relatorios_provider.dart';
import 'sugestoes_provider.dart';
import 'termos_provider.dart';
import 'usuarios_provider.dart';
import 'visitas_provider.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Provedor que expõe o estado do usuário (logado/deslogado)
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

// Provedor que busca o perfil (ator) logado diretamente na tabela public.usuarios
final userProfileProvider = FutureProvider<String?>((ref) async {
  final supabase = ref.watch(supabaseClientProvider);
  final user = supabase.auth.currentUser;

  if (user == null) return null;

  try {
    final res = await supabase
        .from('usuarios')
        .select('perfil')
        .eq('id', user.id)
        .single();
    return res['perfil'] as String?;
  } catch (_) {
    return null;
  }
});

class AuthNotifier extends StateNotifier<AsyncValue<void>> {
  final SupabaseClient _supabase;
  final Ref _ref;

  AuthNotifier(this._supabase, this._ref) : super(const AsyncData(null));

  Future<void> login(String cpf, String password) async {
    state = const AsyncLoading();
    try {
      final cleanCpf = CpfFormatter.getOnlyNumbers(cpf);
      if (cleanCpf.length != 11) {
        throw Exception('CPF deve conter exatamente 11 dígitos.');
      }

      final email = CpfFormatter.toAuthEmail(cleanCpf);
      try {
        await _supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
      } catch (_) {
        throw Exception('CPF ou senha incorretos.');
      }

      _ref.invalidate(userProfileProvider);
      _ref.invalidate(usuarioAtualProvider);
      state = const AsyncData(null);
    } catch (e, stack) {
      state = AsyncError(e, stack);
    }
  }

  Future<void> logout() async {
    try {
      await _supabase.auth.signOut();
    } catch (_) {}
    _ref.invalidate(userProfileProvider);
    _ref.invalidate(usuarioAtualProvider);
    _ref.invalidate(atividadesAlunoProvider);
    _ref.invalidate(atividadesPadraoProvider);
    _ref.invalidate(pendentesValidacaoProvider);
    _ref.invalidate(pendentesRatificacaoProvider);
    _ref.invalidate(historicoAlunoProvider);
    _ref.invalidate(frequenciaHojeProvider);
    _ref.invalidate(faltasAlunoProvider);
    _ref.invalidate(saldoBancoHorasProvider);
    _ref.invalidate(lancamentosBancoHorasProvider);
    _ref.invalidate(configuracoesJornadaProvider);
    _ref.invalidate(abonoProvider);
    _ref.invalidate(anexoAbonoProvider);
    _ref.invalidate(notificacoesProvider);
    _ref.invalidate(notificacoesLocaisProvider);
    _ref.invalidate(notificacoesLidasIdsProvider);
    _ref.invalidate(conversasProvider);
    _ref.invalidate(conversasLocaisProvider);
    _ref.invalidate(mensagensLocaisProvider);
    _ref.invalidate(camposProvider);
    _ref.invalidate(camposAlunoProvider);
    _ref.invalidate(responsaveisCampoLocalProvider);
    _ref.invalidate(resumoCamposCoordProvider);
    _ref.invalidate(alunosDoProfessorProvider);
    _ref.invalidate(avaliacoesProvider);
    _ref.invalidate(relatorioProvider);
    _ref.invalidate(limiarFrequenciaProvider);
    _ref.invalidate(visitasPendentesProvider);
    _ref.invalidate(minhasVisitasProvider);
    _ref.invalidate(camposDoProfessorProvider);
    _ref.invalidate(visitaEmAndamentoProvider);
    _ref.invalidate(legislacoesProvider);
    _ref.invalidate(conflitosControllerProvider);
    _ref.invalidate(sugestoesControllerProvider);
    _ref.invalidate(termoAtivoProvider);
    _ref.invalidate(termoPendenteProvider);
    _ref.invalidate(termosListaProvider);
    _ref.invalidate(usuariosPorPerfilProvider);
  }
}

final authNotifierProvider = StateNotifierProvider<AuthNotifier, AsyncValue<void>>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return AuthNotifier(supabase, ref);
});

final usuarioAtualProvider = FutureProvider.autoDispose<Map<String, String>>((ref) async {
  final supabase = ref.watch(supabaseClientProvider);
  final user = supabase.auth.currentUser;
  final perfil = await ref.watch(userProfileProvider.future);

  String nome = '';
  String perfilNome = 'Aluno';

  switch (perfil?.toLowerCase().trim()) {
    case 'professor':
      perfilNome = 'Professor';
      break;
    case 'supervisor':
      perfilNome = 'Supervisor';
      break;
    case 'coordenacao':
    case 'coordenador':
      perfilNome = 'Coordenador';
      break;
    case 'aluno':
    default:
      perfilNome = 'Aluno';
      break;
  }

  if (user != null) {
    try {
      final res = await supabase
          .from('usuarios')
          .select('nome')
          .eq('id', user.id)
          .maybeSingle();

      if (res != null && res['nome'] != null && (res['nome'] as String).trim().isNotEmpty) {
        nome = (res['nome'] as String).trim();
      } else if (user.userMetadata?['nome'] != null) {
        nome = user.userMetadata!['nome'].toString();
      }
    } catch (_) {}
  }

  if (nome.isEmpty) {
    nome = 'Usuário';
  }

  return {
    'nome': nome,
    'perfil': perfilNome,
  };
});
