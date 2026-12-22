import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/atividades_provider.dart';
import '../../../providers/auth_provider.dart';

final gerenciamentoAtividadesProvider =
    FutureProvider.autoDispose<List<Map<String, dynamic>>>((ref) async {
  final supabase = ref.read(supabaseClientProvider);
  final res = await supabase
      .from('lista_atividades_padrao')
      .select('id, nome, descricao, ativo')
      .isFilter('deleted_at', null)
      .order('nome', ascending: true);

  return (res as List<dynamic>)
      .map((e) => Map<String, dynamic>.from(e as Map))
      .toList();
});

class AtividadesPadraoScreen extends ConsumerWidget {
  const AtividadesPadraoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listaAsync = ref.watch(gerenciamentoAtividadesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Atividades Padrão')),
      body: listaAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Carregando atividades...'),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, color: Colors.red, size: 48),
                const SizedBox(height: 12),
                Text(
                  'Erro ao carregar atividades padrão: $err',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(gerenciamentoAtividadesProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Tentar de novo'),
                ),
              ],
            ),
          ),
        ),
        data: (lista) {
          if (lista.isEmpty) {
            return const Center(
              child: Text('Nenhuma atividade padrão cadastrada.'),
            );
          }

          return ListView.builder(
            itemCount: lista.length,
            itemBuilder: (context, index) {
              final item = lista[index];
              final ativo = item['ativo'] == true;
              final nome = item['nome']?.toString() ?? '';
              final descricao = item['descricao']?.toString();
              final id = item['id'].toString();

              return Dismissible(
                key: Key(id),
                background: Container(
                  color: ativo ? Colors.red : Colors.green,
                  alignment: Alignment.centerRight,
                  padding: const EdgeInsets.only(right: 16),
                  child: Icon(
                    ativo ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white,
                  ),
                ),
                direction: DismissDirection.endToStart,
                confirmDismiss: (dir) async {
                  final acao = ativo ? 'desativar' : 'ativar';
                  final confirmou = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Confirmar'),
                      content: Text('Deseja $acao a atividade "$nome"?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancelar'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Confirmar'),
                        ),
                      ],
                    ),
                  );
                  if (confirmou != true) return false;

                  try {
                    final supabase = ref.read(supabaseClientProvider);
                    final userId = supabase.auth.currentUser?.id;
                    if (userId == null || userId.isEmpty) {
                      throw Exception('Sua sessão expirou. Entre novamente.');
                    }
                    await supabase.from('lista_atividades_padrao').update({
                      'ativo': !ativo,
                      'updated_by': userId,
                    }).eq('id', id);

                    ref.invalidate(gerenciamentoAtividadesProvider);
                    ref.invalidate(atividadesPadraoProvider);
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Erro ao $acao atividade: ${e.toString().replaceAll('Exception: ', '')}',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                  return false;
                },
                child: ListTile(
                  title: Text(
                    nome,
                    style: TextStyle(
                      decoration: ativo ? null : TextDecoration.lineThrough,
                    ),
                  ),
                  subtitle: (descricao != null && descricao.trim().isNotEmpty)
                      ? Text(descricao)
                      : null,
                  trailing: ativo
                      ? const Icon(Icons.check_circle, color: Colors.green)
                      : const Icon(Icons.cancel, color: Colors.grey),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirCriacao(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nova Atividade Padrão'),
      ),
    );
  }

  void _abrirCriacao(BuildContext context, WidgetRef ref) {
    final nomeController = TextEditingController();
    final descController = TextEditingController();
    bool salvando = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (modalCtx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(modalCtx).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nova Atividade',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: nomeController,
                decoration: const InputDecoration(
                  labelText: 'Nome da Atividade',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: descController,
                decoration: const InputDecoration(
                  labelText: 'Descrição Padrão',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: salvando
                    ? null
                    : () async {
                        final nome = nomeController.text.trim();
                        final desc = descController.text.trim();
                        if (nome.isEmpty) {
                          ScaffoldMessenger.of(modalCtx).showSnackBar(
                            const SnackBar(content: Text('Informe o nome da atividade.')),
                          );
                          return;
                        }

                        setModalState(() => salvando = true);
                        try {
                          final supabase = ref.read(supabaseClientProvider);
                          final userId = supabase.auth.currentUser?.id;
                          if (userId == null || userId.isEmpty) {
                            throw Exception('Sua sessão expirou. Entre novamente.');
                          }
                          await supabase.from('lista_atividades_padrao').insert({
                            'nome': nome,
                            if (desc.isNotEmpty) 'descricao': desc,
                            'ativo': true,
                            'created_by': userId,
                          });

                          ref.invalidate(gerenciamentoAtividadesProvider);
                          ref.invalidate(atividadesPadraoProvider);
                          if (ctx.mounted) Navigator.pop(ctx);
                        } catch (e) {
                          setModalState(() => salvando = false);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Erro ao salvar atividade: ${e.toString().replaceAll('Exception: ', '')}',
                                ),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      },
                child: Text(salvando ? 'SALVANDO...' : 'SALVAR'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
