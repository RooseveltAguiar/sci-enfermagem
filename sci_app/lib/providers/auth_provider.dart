import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/cpf_formatter.dart';

final supabaseClientProvider = Provider<SupabaseClient>((ref) {
  return Supabase.instance.client;
});

// Provedor que expõe o estado do usuário (logado/deslogado)
final authStateProvider = StreamProvider<AuthState>((ref) {
  return ref.watch(supabaseClientProvider).auth.onAuthStateChange;
});

// Mantidos temporariamente (não são preenchidos no login; ver relatório do Pacote 02)
final demoProfileProvider = StateProvider<String?>((ref) => null);
final demoUserNomeProvider = StateProvider<String?>((ref) => null);

// Provedor que busca o perfil (ator) logado diretamente na tabela public.usuarios
final userProfileProvider = FutureProvider<String?>((ref) async {
  final demoPerfil = ref.watch(demoProfileProvider);
  if (demoPerfil != null) return demoPerfil;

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

      _ref.read(demoProfileProvider.notifier).state = null;
      _ref.read(demoUserNomeProvider.notifier).state = null;
      _ref.invalidate(userProfileProvider);
      _ref.invalidate(usuarioAtualProvider);
      state = const AsyncData(null);
    } catch (e, stack) {
      state = AsyncError(e, stack);
    }
  }

  Future<void> logout() async {
    _ref.read(demoProfileProvider.notifier).state = null;
    _ref.read(demoUserNomeProvider.notifier).state = null;
    _ref.invalidate(userProfileProvider);
    _ref.invalidate(usuarioAtualProvider);
    try {
      await _supabase.auth.signOut();
    } catch (_) {}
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
  final demoNome = ref.watch(demoUserNomeProvider);

  String nome = demoNome ?? '';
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

  if (nome.isEmpty && user != null) {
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
