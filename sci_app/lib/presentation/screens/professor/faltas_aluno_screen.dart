import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/frequencia_provider.dart';

final faltasAlunoProvider =
    FutureProvider.autoDispose.family<List<Frequencia>, String>((ref, alunoId) async {
  final supabase = ref.read(supabaseClientProvider);
  final response = await supabase
      .from('frequencias')
      .select(
          '*, usuarios!frequencias_aluno_id_fkey(nome), alocacoes_alunos(campos_estagio(nome)), turnos(tipo)')
      .eq('aluno_id', alunoId)
      .inFilter('status', const ['ausente', 'rejeitado', 'abonado_pend_ratificacao'])
      .isFilter('deleted_at', null)
      .order('data_registro', ascending: false);

  return (response as List)
      .map((json) => Frequencia.fromJson(Map<String, dynamic>.from(json as Map)))
      .toList();
});

class FaltasAlunoScreen extends ConsumerWidget {
  final String alunoId;

  const FaltasAlunoScreen({super.key, required this.alunoId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final faltasAsync = ref.watch(faltasAlunoProvider(alunoId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Faltas do aluno'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar',
            onPressed: () => ref.invalidate(faltasAlunoProvider(alunoId)),
          ),
        ],
      ),
      body: faltasAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(semanticsLabel: 'Carregando...'),
        ),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Text(
              'Erro ao carregar faltas: $err',
              textAlign: TextAlign.center,
            ),
          ),
        ),
        data: (faltas) {
          if (faltas.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.check_circle_outline, size: 56, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Nenhuma falta para abonar.',
                      style: TextStyle(fontSize: 16, color: Colors.black54),
                    ),
                  ],
                ),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async => ref.refresh(faltasAlunoProvider(alunoId).future),
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: faltas.length,
              itemBuilder: (context, index) {
                final freq = faltas[index];
                final dataFormatada = _formatarData(freq.dataRegistro);
                final statusLabel = _statusEmPortugues(freq.status);
                final statusColor = _corStatus(freq.status);

                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: statusColor.withValues(alpha: 0.14),
                      child: Icon(_iconeStatus(freq.status), color: statusColor),
                    ),
                    title: Text(
                      dataFormatada,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(freq.campoNome ?? 'Campo não informado'),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: statusColor.withValues(alpha: 0.35)),
                          ),
                          child: Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await context.push('/frequencia/${freq.id}/auditoria');
                      ref.invalidate(faltasAlunoProvider(alunoId));
                    },
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }

  String _formatarData(String isoDate) {
    final datePart = isoDate.split('T').first;
    final parts = datePart.split('-');
    if (parts.length == 3) {
      return '${parts[2]}/${parts[1]}/${parts[0]}';
    }
    return isoDate;
  }

  String _statusEmPortugues(String status) {
    switch (status) {
      case 'ausente':
        return 'Ausente';
      case 'rejeitado':
        return 'Rejeitado';
      case 'abonado_pend_ratificacao':
        return 'Abono pendente de ratificação';
      default:
        return status;
    }
  }

  Color _corStatus(String status) {
    switch (status) {
      case 'ausente':
        return Colors.grey.shade700;
      case 'rejeitado':
        return Colors.red.shade700;
      case 'abonado_pend_ratificacao':
        return Colors.blue.shade700;
      default:
        return Colors.orange.shade700;
    }
  }

  IconData _iconeStatus(String status) {
    switch (status) {
      case 'ausente':
        return Icons.person_off_outlined;
      case 'rejeitado':
        return Icons.cancel_outlined;
      case 'abonado_pend_ratificacao':
        return Icons.description_outlined;
      default:
        return Icons.help_outline;
    }
  }
}
