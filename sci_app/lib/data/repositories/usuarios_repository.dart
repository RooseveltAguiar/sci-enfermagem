import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/usuario_model.dart';

class UsuariosRepository {
  final SupabaseClient _supabase;

  UsuariosRepository([SupabaseClient? supabase])
      : _supabase = supabase ?? Supabase.instance.client;

  Future<List<UsuarioModel>> listarUsuariosPorPerfil(String perfil) async {
    final response = await _supabase
        .from('usuarios')
        .select()
        .eq('perfil', perfil)
        .order('nome', ascending: true);

    return (response as List<dynamic>)
        .map((e) => UsuarioModel.fromJson(e as Map<String, dynamic>))
        .where((u) => u.cpf != '00000000000')
        .toList();
  }

  Future<bool> verificarDuplicidadeCpf(String cpf) async {
    final cpfDigits = cpf.replaceAll(RegExp(r'\D'), '');
    final response = await _supabase
        .from('usuarios')
        .select('id')
        .eq('cpf', cpfDigits);

    if ((response as List<dynamic>).isNotEmpty) return true;

    final responseMasked = await _supabase
        .from('usuarios')
        .select('id')
        .eq('cpf', cpf);
    return (responseMasked as List<dynamic>).isNotEmpty;
  }

  String _extrairMensagemErro(dynamic raw) {
    if (raw is Map && raw['error'] != null) {
      final msg = raw['error'].toString().trim();
      if (msg.isNotEmpty) return msg;
    }
    if (raw is String && raw.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map && decoded['error'] != null) {
          final msg = decoded['error'].toString().trim();
          if (msg.isNotEmpty) return msg;
        }
      } catch (_) {}
    }
    return 'Falha ao criar usuário.';
  }

  Future<Map<String, dynamic>> criarUsuario({
    required String cpf,
    required String nome,
    required String perfil,
    String? email,
  }) async {
    final cpfDigits = cpf.replaceAll(RegExp(r'\D'), '');
    if (cpfDigits.length != 11) {
      throw Exception('CPF inválido. Informe os 11 dígitos.');
    }

    final nomeLimpo = nome.trim();
    final emailInformado = (email != null && email.trim().isNotEmpty)
        ? email.trim().toLowerCase()
        : null;

    final FunctionResponse res;
    try {
      res = await _supabase.functions.invoke(
        'criar-usuario',
        body: {
          'cpf': cpfDigits,
          'nome': nomeLimpo,
          'perfil': perfil,
          'email': emailInformado,
        },
      );
    } on FunctionException catch (e) {
      throw Exception(_extrairMensagemErro(e.details));
    }

    if (res.status != 200) {
      throw Exception(_extrairMensagemErro(res.data));
    }

    final data = res.data is Map
        ? Map<String, dynamic>.from(res.data as Map)
        : <String, dynamic>{};

    return {
      'id': data['id'],
      'senha_temporaria': data['senha_temporaria'],
    };
  }

  Future<void> editarUsuario({
    required String id,
    required String nome,
    String? email,
  }) async {
    await _supabase.from('usuarios').update({
      'nome': nome,
      'email': email,
    }).eq('id', id);
  }

  Future<void> desativarUsuario(String id) async {
    await _supabase.from('usuarios').update({
      'ativo': false,
      'deleted_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', id);
  }

  Future<void> reativarUsuario(String id) async {
    await _supabase.from('usuarios').update({
      'ativo': true,
      'deleted_at': null,
    }).eq('id', id);
  }
}
