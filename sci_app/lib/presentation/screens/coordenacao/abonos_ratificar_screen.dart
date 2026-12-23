import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/abono_provider.dart';
import '../../../providers/frequencia_provider.dart';
import '../../widgets/confirmation_bottom_sheet.dart';
import '../../widgets/status_chip.dart';

class AbonosRatificarScreen extends ConsumerWidget {
  const AbonosRatificarScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frequenciasAsync = ref.watch(pendentesRatificacaoProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Abonos para ratificar'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Atualizar abonos pendentes',
            onPressed: () {
              ref.read(pendentesRatificacaoProvider.notifier).loadPendentesRatificacao();
            },
          ),
        ],
      ),
      body: frequenciasAsync.when(
        data: (frequencias) {
          if (frequencias.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inventory_2_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text('Nenhum abono pendente de ratificação.', style: TextStyle(fontSize: 16)),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async =>
                ref.read(pendentesRatificacaoProvider.notifier).loadPendentesRatificacao(),
            child: ListView.builder(
              itemCount: frequencias.length,
              padding: const EdgeInsets.all(8.0),
              itemBuilder: (context, index) {
                final frequencia = frequencias[index];
                final anexoAsync = ref.watch(anexoAbonoProvider(frequencia.id));

                return Card(
                  elevation: 2,
                  margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                frequencia.alunoNome ?? 'Aluno Desconhecido',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            const StatusChip(status: FrequenciaStatus.abonadoPendRatificacao),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Data da falta: ${_formatarData(frequencia.dataRegistro)}'),
                        const SizedBox(height: 4),
                        Text('Campo: ${frequencia.campoNome ?? 'Não informado'}'),
                        const SizedBox(height: 8),
                        anexoAsync.when(
                          loading: () => const Text(
                            'Carregando justificativa e anexo...',
                            style: TextStyle(fontSize: 13, color: Colors.grey),
                          ),
                          error: (err, _) => Text(
                            'Erro ao carregar dados do abono: $err',
                            style: const TextStyle(fontSize: 13, color: Colors.red),
                          ),
                          data: (anexo) {
                            if (anexo == null) {
                              return const Text(
                                'Sem justificativa ou anexo encontrado.',
                                style: TextStyle(fontSize: 13, color: Colors.grey),
                              );
                            }
                            return Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: Colors.blue.shade100),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Justificativa do professor:',
                                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(anexo.justificativa, style: const TextStyle(fontSize: 13)),
                                  if (!anexo.temDocumento) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Abono sem documento anexado.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                        color: Colors.grey.shade700,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                        const Divider(height: 24),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (anexoAsync.value?.temDocumento == true)
                              TextButton.icon(
                                onPressed: () => _mostrarAnexoModal(context, anexoAsync.value!),
                                icon: const Icon(Icons.file_present),
                                label: const Text('Ver anexo'),
                              ),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                              onPressed: () => _showRecusarDialog(context, ref, frequencia.id),
                              child: const Text('Recusar'),
                            ),
                            FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: Colors.teal),
                              onPressed: () {
                                ConfirmationBottomSheet.show(
                                  context,
                                  title: 'Ratificar Abono',
                                  message:
                                      'Confirma a ratificação? A ausência será computada como presença.',
                                  confirmText: 'Ratificar',
                                  onConfirm: () async {
                                    try {
                                      await ref
                                          .read(pendentesRatificacaoProvider.notifier)
                                          .ratificarAbono(frequencia.id);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(content: Text('Abono ratificado.')),
                                        );
                                      }
                                    } catch (e) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Erro: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
                                            ),
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                      }
                                    }
                                  },
                                );
                              },
                              child: const Text('Ratificar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          );
        },
        loading: () =>
            const Center(child: CircularProgressIndicator(semanticsLabel: 'Carregando...')),
        error: (err, stack) => Center(child: Text('Erro: $err')),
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

  void _mostrarAnexoModal(BuildContext context, AnexoAbonoInfo anexo) {
    final nomeArquivo = anexo.nomeArquivo ?? 'Documento';
    final signedUrl = anexo.signedUrl ?? '';
    final mimeType = anexo.mimeType ?? '';
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(nomeArquivo),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'A URL assinada abaixo é temporária (válida por 60 minutos) para acesso seguro ao bucket privado:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: SelectableText(
                  signedUrl,
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace'),
                ),
              ),
              const SizedBox(height: 16),
              if (mimeType.contains('image') && signedUrl.isNotEmpty)
                Center(
                  child: Image.network(
                    signedUrl,
                    errorBuilder: (context, error, stackTrace) => const Text(
                      'Não foi possível carregar a pré-visualização da imagem.',
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }

  void _showRecusarDialog(BuildContext context, WidgetRef ref, String frequenciaId) {
    final textController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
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
                'Recusar Abono',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.red),
              ),
              const SizedBox(height: 16),
              const Text('Motivo (Mínimo de 20 caracteres):'),
              const SizedBox(height: 8),
              TextField(
                controller: textController,
                maxLines: 3,
                decoration: const InputDecoration(border: OutlineInputBorder()),
              ),
              const SizedBox(height: 24),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () async {
                  final justificativa = textController.text.trim();
                  if (justificativa.length < 20) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(content: Text('Mínimo 20 caracteres.')),
                    );
                    return;
                  }
                  Navigator.pop(ctx);
                  try {
                    await ref
                        .read(pendentesRatificacaoProvider.notifier)
                        .recusarAbono(frequenciaId, justificativa);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Abono recusado.')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Erro: ${e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '')}',
                          ),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  }
                },
                child: const Text('Confirmar Recusa'),
              ),
            ],
          ),
        );
      },
    );
  }
}
