import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/auth_provider.dart';
import '../../widgets/confirmation_bottom_sheet.dart';
import '../../widgets/logout_button.dart';

final limiarFrequenciaProvider = FutureProvider.autoDispose<double>((ref) async {
  final supabase = ref.read(supabaseClientProvider);
  final row = await supabase
      .from('configuracoes')
      .select('valor')
      .eq('chave', 'freq_limiar_pct')
      .isFilter('escopo_id', null)
      .isFilter('deleted_at', null)
      .maybeSingle();

  if (row == null || row['valor'] == null) {
    throw Exception('Configuração freq_limiar_pct não encontrada no banco.');
  }

  final parsed = double.tryParse(row['valor'].toString().trim());
  if (parsed == null) {
    throw Exception('Valor inválido para freq_limiar_pct: ${row['valor']}');
  }
  return parsed.clamp(50.0, 100.0);
});

class ConfiguracoesScreen extends ConsumerStatefulWidget {
  const ConfiguracoesScreen({super.key});

  @override
  ConsumerState<ConfiguracoesScreen> createState() =>
      _ConfiguracoesScreenState();
}

class _ConfiguracoesScreenState extends ConsumerState<ConfiguracoesScreen> {
  double? _limiarEditado;
  bool _salvando = false;

  Future<void> _salvarLimiar(double valor) async {
    setState(() => _salvando = true);
    try {
      final supabase = ref.read(supabaseClientProvider);
      final userId = supabase.auth.currentUser?.id;
      final res = await supabase
          .from('configuracoes')
          .update({
            'valor': valor.round().toString(),
            'updated_by': ?userId,
          })
          .eq('chave', 'freq_limiar_pct')
          .isFilter('escopo_id', null)
          .select('id');

      if ((res as List).isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Erro ao salvar limiar: nenhuma configuração foi atualizada.',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      setState(() => _limiarEditado = null);
      ref.invalidate(limiarFrequenciaProvider);
      await ref.read(limiarFrequenciaProvider.future);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Limiar atualizado com sucesso!')),
        );
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao salvar limiar: $msg'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final limiarAsync = ref.watch(limiarFrequenciaProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Configurações do Sistema'),
        actions: const [
          LogoutButton(),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Limiar de Risco de Frequência',
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Define a porcentagem mínima de presença para que o aluno não entre na faixa de risco (alerta vermelho).',
                    ),
                    const SizedBox(height: 24),
                    limiarAsync.when(
                      loading: () => const Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 24.0),
                          child: CircularProgressIndicator(),
                        ),
                      ),
                      error: (err, _) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Erro ao carregar limiar: ${err.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
                            style: const TextStyle(color: Colors.red),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            icon: const Icon(Icons.refresh),
                            label: const Text('Tentar novamente'),
                            onPressed: () {
                              setState(() => _limiarEditado = null);
                              ref.invalidate(limiarFrequenciaProvider);
                            },
                          ),
                        ],
                      ),
                      data: (limiarBanco) {
                        final limiar = (_limiarEditado ?? limiarBanco).clamp(50.0, 100.0);
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Valor Atual:'),
                                Text(
                                  '${limiar.round()}%',
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal,
                                  ),
                                ),
                              ],
                            ),
                            Semantics(
                              label:
                                  'Seletor de Limiar de Risco de Frequência, valor atual ${limiar.round()}%',
                              child: Slider(
                                value: limiar,
                                min: 50,
                                max: 100,
                                divisions: 10,
                                label: '${limiar.round()}%',
                                onChanged: _salvando
                                    ? null
                                    : (val) => setState(() => _limiarEditado = val),
                              ),
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(48),
                              ),
                              onPressed: _salvando
                                  ? null
                                  : () {
                                      ConfirmationBottomSheet.show(
                                        context,
                                        title: 'Alterar Limiar?',
                                        message:
                                            'Esta alteração afeta o cálculo de risco de todos os alunos imediatamente. Deseja confirmar?',
                                        confirmText: 'Salvar Configuração',
                                        onConfirm: () => _salvarLimiar(limiar),
                                      );
                                    },
                              child: Text(_salvando ? 'SALVANDO...' : 'SALVAR'),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.checklist_outlined, color: Colors.teal),
                title: const Text(
                  'Atividades padrão',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: const Text(
                  'Gerencie a lista de procedimentos disponíveis para registro pelos alunos.',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/coordenacao/atividades-padrao'),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              color: Colors.red.shade50,
              child: const ListTile(
                leading: Icon(Icons.exit_to_app, color: Colors.redAccent),
                title: Text(
                  'Sessão do Usuário',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text('Encerra a sessão atual e retorna à tela de login.'),
                trailing: LogoutButton(showLabel: true),
              ),
            ),
            const SizedBox(height: 16),
            const Opacity(
              opacity: 0.5,
              child: Card(
                child: ListTile(
                  leading: Icon(Icons.settings_applications),
                  title: Text('Integração Acadêmica (Em breve)'),
                  subtitle: Text(
                    'Configurações do módulo de integração com o sistema acadêmico.',
                  ),
                  trailing: Icon(Icons.lock),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
