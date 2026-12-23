import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sci_app/presentation/screens/shared/frequencia_auditoria_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:sci_app/providers/frequencia_provider.dart';

void main() {
  Widget buildScreen({
    required String perfil,
    required String status,
  }) {
    final freq = Frequencia(
      id: 'freq-1',
      alunoId: 'aluno-1',
      dataRegistro: '2026-12-22',
      status: status,
      gpsDisponivel: false,
      mockLocationDetectado: false,
    );

    return ProviderScope(
      overrides: [
        userProfileProvider.overrideWith((ref) async => perfil),
        frequenciaDetalheProvider('freq-1').overrideWith((ref) async => freq),
        auditoriaFrequenciaProvider('freq-1').overrideWith(
          (ref) async => [
            {
              'status_novo': status,
              'ator_nome': 'Sistema',
              'timestamp_alteracao': '2026-12-22 05:00',
            },
          ],
        ),
      ],
      child: const MaterialApp(
        home: FrequenciaAuditoriaScreen(frequenciaId: 'freq-1'),
      ),
    );
  }

  testWidgets('Aluno com falta não vê botão de abono e vê aviso orientativo',
      (tester) async {
    await tester.pumpWidget(buildScreen(perfil: 'aluno', status: 'ausente'));
    await tester.pumpAndSettle();

    expect(find.text('REGISTRAR ABONO'), findsNothing);
    expect(find.text('SOLICITAR ABONO'), findsNothing);
    expect(
      find.text(
        'Para abonar esta falta, entregue o atestado ao professor do seu campo.',
      ),
      findsOneWidget,
    );
  });

  testWidgets(
      'Professor com falta vê REGISTRAR ABONO e modal mantém CONFIRMAR ENVIO desabilitado sem arquivo',
      (tester) async {
    await tester.pumpWidget(buildScreen(perfil: 'professor', status: 'ausente'));
    await tester.pumpAndSettle();

    final registrarBtn = find.text('REGISTRAR ABONO');
    expect(registrarBtn, findsOneWidget);
    await tester.tap(registrarBtn);
    await tester.pumpAndSettle();

    expect(find.text('Registrar abono'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField),
      'Estava em atendimento médico de emergência com atestado comprovado neste dia.',
    );
    await tester.pump();

    final confirmarBtnFinder =
        find.widgetWithText(FilledButton, 'CONFIRMAR ENVIO');
    expect(confirmarBtnFinder, findsOneWidget);
    final confirmarBtn = tester.widget<FilledButton>(confirmarBtnFinder);
    expect(confirmarBtn.onPressed, isNull);
  });

  testWidgets('Supervisor com falta não vê botão nem aviso do aluno',
      (tester) async {
    await tester.pumpWidget(buildScreen(perfil: 'supervisor', status: 'ausente'));
    await tester.pumpAndSettle();

    expect(find.text('REGISTRAR ABONO'), findsNothing);
    expect(find.text('SOLICITAR ABONO'), findsNothing);
    expect(
      find.text(
        'Para abonar esta falta, entregue o atestado ao professor do seu campo.',
      ),
      findsNothing,
    );
  });

  testWidgets('Coordenação vê Ratificar/Recusar em abono pendente de ratificação',
      (tester) async {
    await tester.pumpWidget(
      buildScreen(perfil: 'coordenacao', status: 'abonado_pend_ratificacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('RATIFICAR ABONO'), findsOneWidget);
    expect(find.text('RECUSAR ABONO...'), findsOneWidget);
  });

  testWidgets('Professor não vê Ratificar/Recusar em abono pendente',
      (tester) async {
    await tester.pumpWidget(
      buildScreen(perfil: 'professor', status: 'abonado_pend_ratificacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('RATIFICAR ABONO'), findsNothing);
    expect(find.text('RECUSAR ABONO...'), findsNothing);
  });

  testWidgets('Supervisor não vê Ratificar/Recusar em abono pendente',
      (tester) async {
    await tester.pumpWidget(
      buildScreen(perfil: 'supervisor', status: 'abonado_pend_ratificacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('RATIFICAR ABONO'), findsNothing);
    expect(find.text('RECUSAR ABONO...'), findsNothing);
  });

  testWidgets('Supervisor vê VALIDAR PRESENÇA e REJEITAR... em pendente_validacao',
      (tester) async {
    await tester.pumpWidget(
      buildScreen(perfil: 'supervisor', status: 'pendente_validacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('VALIDAR PRESENÇA'), findsOneWidget);
    expect(find.text('REJEITAR...'), findsOneWidget);
  });

  testWidgets('Professor e Coordenação não veem REJEITAR... em pendente_validacao',
      (tester) async {
    await tester.pumpWidget(
      buildScreen(perfil: 'professor', status: 'pendente_validacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('VALIDAR PRESENÇA'), findsOneWidget);
    expect(find.text('REJEITAR...'), findsNothing);

    await tester.pumpWidget(
      buildScreen(perfil: 'coordenacao', status: 'pendente_validacao'),
    );
    await tester.pumpAndSettle();

    expect(find.text('VALIDAR PRESENÇA'), findsOneWidget);
    expect(find.text('REJEITAR...'), findsNothing);
  });
}
