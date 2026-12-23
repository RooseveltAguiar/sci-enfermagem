import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/auth_provider.dart';
import '../../widgets/confirmation_bottom_sheet.dart';

class AtividadesValidacaoData {
  final String alunoNome;
  final List<Map<String, dynamic>> atividades;

  const AtividadesValidacaoData({
    required this.alunoNome,
    required this.atividades,
  });
}

final atividadesParaValidarProvider =
    FutureProvider.family.autoDispose<AtividadesValidacaoData, String>((ref, alunoId) async {
  final supabase = ref.read(supabaseClientProvider);

  String alunoNome = 'Aluno';
  try {
    final pubUser = await supabase
        .from('vw_usuarios_publico')
        .select('nome')
        .eq('id', alunoId)
        .maybeSingle();
    if (pubUser != null && pubUser['nome'] != null && pubUser['nome'].toString().trim().isNotEmpty) {
      alunoNome = pubUser['nome'].toString().trim();
    } else {
      final usr = await supabase
          .from('usuarios')
          .select('nome')
          .eq('id', alunoId)
          .maybeSingle();
      if (usr != null && usr['nome'] != null && usr['nome'].toString().trim().isNotEmpty) {
        alunoNome = usr['nome'].toString().trim();
      }
    }
  } catch (_) {}

  final res = await supabase
      .from('atividades')
      .select('id, tipo, descricao_outra, data_registro, status, lista_atividades_padrao(nome)')
      .eq('aluno_id', alunoId)
      .eq('status', 'pendente_validacao')
      .isFilter('deleted_at', null)
      .order('data_registro', ascending: true);

  final atividades = (res as List<dynamic>).map((raw) {
    final row = Map<String, dynamic>.from(raw as Map);
    final tipo = (row['tipo'] ?? '').toString().toLowerCase().trim();
    final padrao = row['lista_atividades_padrao'];
    final nomePadrao = padrao is Map ? padrao['nome']?.toString() : null;
    final descOutra = row['descricao_outra']?.toString();
    final nome = tipo == 'padrao'
        ? (nomePadrao ?? 'Atividade padrão')
        : (descOutra ?? nomePadrao ?? 'Atividade');

    return <String, dynamic>{
      'id': row['id'].toString(),
      'nome': nome,
      'tipo': tipo,
      'status': row['status']?.toString() ?? 'pendente_validacao',
      'data_registro': row['data_registro']?.toString() ?? '',
      if (tipo == 'outra' && descOutra != null && descOutra.trim().isNotEmpty)
        'descricao_outra': descOutra.trim(),
    };
  }).toList();

  return AtividadesValidacaoData(
    alunoNome: alunoNome,
    atividades: atividades,
  );
});

class ValidarAtividadeDetalheScreen extends ConsumerWidget {
  final String alunoId;

  const ValidarAtividadeDetalheScreen({super.key, required this.alunoId});

  String _formatarDataBR(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final dateOnly = trimmed.split('T').first.split(' ').first;
    final parts = dateOnly.split('-');
    if (parts.length == 3 && parts[0].length == 4) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return dateOnly;
  }

  Future<void> _validarTodas(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> atividades,
  ) async {
    final supabase = ref.read(supabaseClientProvider);
    final userId = supabase.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sua sessão expirou. Entre novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final ids = atividades.map((a) => a['id'].toString()).toList();
    try {
      final updated = await supabase
          .from('atividades')
          .update({
            'status': 'validado',
            'validado_por': userId,
            'validado_em': DateTime.now().toUtc().toIso8601String(),
            'updated_by': userId,
          })
          .inFilter('id', ids)
          .select('id');

      final updatedCount = (updated as List).length;
      if (updatedCount < ids.length) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Algumas atividades não puderam ser atualizadas. Você é o supervisor deste campo?',
              ),
              backgroundColor: Colors.orange.shade800,
            ),
          );
        }
        return;
      }

      ref.invalidate(atividadesParaValidarProvider(alunoId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Atividades validadas com sucesso!'),
            backgroundColor: Color(0xFF1B6B45),
          ),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          final perfil = ref.read(userProfileProvider).value;
          if (perfil == 'professor') {
            context.go('/professor/home');
          } else if (perfil == 'coordenacao') {
            context.go('/coordenacao/home');
          } else {
            context.go('/supervisor/home');
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao validar atividades: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _rejeitarTodas(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> atividades,
    String justificativa,
  ) async {
    final supabase = ref.read(supabaseClientProvider);
    final userId = supabase.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Sua sessão expirou. Entre novamente.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    final ids = atividades.map((a) => a['id'].toString()).toList();
    try {
      final updated = await supabase
          .from('atividades')
          .update({
            'status': 'rejeitado',
            'justificativa_rejeicao': justificativa,
            'validado_por': userId,
            'validado_em': DateTime.now().toUtc().toIso8601String(),
            'updated_by': userId,
          })
          .inFilter('id', ids)
          .select('id');

      final updatedCount = (updated as List).length;
      if (updatedCount < ids.length) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text(
                'Algumas atividades não puderam ser atualizadas. Você é o supervisor deste campo?',
              ),
              backgroundColor: Colors.orange.shade800,
            ),
          );
        }
        return;
      }

      ref.invalidate(atividadesParaValidarProvider(alunoId));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Atividades rejeitadas.')),
        );
        if (context.canPop()) {
          context.pop();
        } else {
          final perfil = ref.read(userProfileProvider).value;
          if (perfil == 'professor') {
            context.go('/professor/home');
          } else if (perfil == 'coordenacao') {
            context.go('/coordenacao/home');
          } else {
            context.go('/supervisor/home');
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao rejeitar atividades: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final atividadesAsync = ref.watch(atividadesParaValidarProvider(alunoId));

    return Scaffold(
      appBar: AppBar(title: const Text('Validar Atividades')),
      body: atividadesAsync.when(
        data: (dados) {
          final atividades = dados.atividades;
          if (atividades.isEmpty) {
            return const Center(
              child: Text('Nenhuma atividade pendente para este aluno.'),
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                margin: const EdgeInsets.all(16),
                child: ListTile(
                  leading: const CircleAvatar(child: Icon(Icons.person)),
                  title: Text('Aluno: ${dados.alunoNome}'),
                  subtitle: Text('${atividades.length} atividade(s) pendente(s)'),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  'Atividades Relatadas:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: atividades.length,
                  itemBuilder: (context, index) {
                    final a = atividades[index];
                    final dataBr = _formatarDataBR(a['data_registro']?.toString() ?? '');
                    return ListTile(
                      leading: const Icon(Icons.check_circle_outline),
                      title: Text(htmlEscape.convert(a['nome'].toString())),
                      subtitle: dataBr.isNotEmpty ? Text('Data: $dataBr') : null,
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.green,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: const Icon(Icons.done_all),
                        label: const Text('VALIDAR TODAS'),
                        onPressed: () {
                          ConfirmationBottomSheet.show(
                            context,
                            title: 'Validar Atividades',
                            message:
                                'Confirma a validação de todas as ${atividades.length} atividades?',
                            confirmText: 'Validar',
                            onConfirm: () => _validarTodas(context, ref, atividades),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        icon: const Icon(Icons.close),
                        label: const Text('REJEITAR...'),
                        onPressed: () => _abrirRejeitarDialog(context, ref, atividades),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Carregando...'),
        ),
        error: (err, stack) => Center(child: Text('Erro: $err')),
      ),
    );
  }

  void _abrirRejeitarDialog(
    BuildContext context,
    WidgetRef ref,
    List<Map<String, dynamic>> atividades,
  ) {
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 24,
          right: 24,
          top: 24,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Rejeitar Atividades',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red),
            ),
            const SizedBox(height: 16),
            const Text('Descreva o motivo da rejeição (mínimo de 20 caracteres):'),
            TextField(
              controller: controller,
              maxLines: 3,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () async {
                final just = controller.text.trim();
                if (just.length >= 20) {
                  Navigator.pop(ctx);
                  await _rejeitarTodas(context, ref, atividades, just);
                } else {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    const SnackBar(
                      content: Text('Justificativa muito curta (mín. 20 caracteres).'),
                    ),
                  );
                }
              },
              child: const Text('CONFIRMAR REJEIÇÃO'),
            ),
          ],
        ),
      ),
    );
  }
}
