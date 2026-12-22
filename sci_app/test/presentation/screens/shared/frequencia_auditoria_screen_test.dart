import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sci_app/presentation/screens/shared/frequencia_auditoria_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:sci_app/providers/frequencia_provider.dart';

void main() {
  testWidgets(
      'Modal de solicitar abono mantém botão CONFIRMAR ENVIO desabilitado sem arquivo',
      (tester) async {
    final freqAusente = Frequencia(
      id: 'freq-1',
      alunoId: 'aluno-1',
      dataRegistro: '2026-12-22',
      status: 'ausente',
      gpsDisponivel: false,
      mockLocationDetectado: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userProfileProvider.overrideWith((ref) async => 'aluno'),
          frequenciaDetalheProvider('freq-1')
              .overrideWith((ref) async => freqAusente),
          auditoriaFrequenciaProvider('freq-1').overrideWith(
            (ref) async => [
              {
                'status_novo': 'ausente',
                'ator_nome': 'Sistema',
                'timestamp_alteracao': '2026-12-22 05:00',
              },
            ],
          ),
        ],
        child: const MaterialApp(
          home: FrequenciaAuditoriaScreen(frequenciaId: 'freq-1'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final solicitarBtn = find.text('SOLICITAR ABONO');
    expect(solicitarBtn, findsOneWidget);
    await tester.tap(solicitarBtn);
    await tester.pumpAndSettle();

    // Digita justificativa válida (>= 50 caracteres), mas sem anexar arquivo
    await tester.enterText(
      find.byType(TextField),
      'Estava em atendimento médico de emergência com atestado comprovado neste dia.',
    );
    await tester.pump();

    final confirmarBtnFinder = find.widgetWithText(FilledButton, 'CONFIRMAR ENVIO');
    expect(confirmarBtnFinder, findsOneWidget);
    final confirmarBtn = tester.widget<FilledButton>(confirmarBtnFinder);
    expect(confirmarBtn.onPressed, isNull);
  });
}
