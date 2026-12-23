import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../providers/frequencia_provider.dart';

class ValidarListaScreen extends ConsumerWidget {
  const ValidarListaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pendentesAsync = ref.watch(pendentesValidacaoProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Lista de Validação')),
      body: pendentesAsync.when(
        data: (frequencias) {
          if (frequencias.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async =>
                  ref.read(pendentesValidacaoProvider.notifier).loadPendentesValidacao(),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 120),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Column(
                        children: [
                          Icon(Icons.check_circle_outline, size: 64, color: Colors.grey),
                          SizedBox(height: 16),
                          Text(
                            'Nenhuma presença pendente de validação.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async =>
                ref.read(pendentesValidacaoProvider.notifier).loadPendentesValidacao(),
            child: ListView.builder(
              itemCount: frequencias.length,
              itemBuilder: (context, index) {
                final freq = frequencias[index];
                return ListTile(
                  title: Text(freq.alunoNome ?? 'Aluno'),
                  subtitle: Text(freq.dataRegistro),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    context.push('/supervisor/home/validar/${freq.id}');
                  },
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
}
