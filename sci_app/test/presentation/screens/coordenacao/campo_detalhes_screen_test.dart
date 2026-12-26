import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sci_app/presentation/screens/coordenacao/campo_detalhes_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}
class MockSupabaseQueryBuilder extends Mock implements SupabaseQueryBuilder {}
class MockGoTrueClient extends Mock implements GoTrueClient {}
class MockUser extends Mock implements User {}

class FakeFilterBuilder extends Fake
    implements PostgrestFilterBuilder<List<Map<String, dynamic>>> {
  final List<Map<String, dynamic>> _listValue;
  final Map<String, dynamic>? _singleValue;

  FakeFilterBuilder({
    this._listValue = const [],
    this._singleValue,
  });

  @override
  PostgrestFilterBuilder<List<Map<String, dynamic>>> eq(String column, Object value) => this;

  @override
  PostgrestFilterBuilder<List<Map<String, dynamic>>> isFilter(String column, Object? value) => this;

  @override
  PostgrestTransformBuilder<List<Map<String, dynamic>>> order(
    String column, {
    bool ascending = true,
    bool nullsFirst = false,
    String? referencedTable,
  }) =>
      FakeListTransformBuilder(_listValue);

  @override
  PostgrestTransformBuilder<List<Map<String, dynamic>>> limit(
    int count, {
    String? referencedTable,
  }) =>
      FakeListTransformBuilder(_listValue);

  @override
  PostgrestTransformBuilder<Map<String, dynamic>?> maybeSingle() =>
      FakeMaybeSingleTransformBuilder(_singleValue);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(List<Map<String, dynamic>> value) onValue, {
    Function? onError,
  }) =>
      Future.value(_listValue).then(onValue, onError: onError);
}

class FakeListTransformBuilder extends Fake
    implements PostgrestTransformBuilder<List<Map<String, dynamic>>> {
  final List<Map<String, dynamic>> _value;
  FakeListTransformBuilder(this._value);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(List<Map<String, dynamic>> value) onValue, {
    Function? onError,
  }) =>
      Future.value(_value).then(onValue, onError: onError);
}

class FakeMaybeSingleTransformBuilder extends Fake
    implements PostgrestTransformBuilder<Map<String, dynamic>?> {
  final Map<String, dynamic>? _value;
  FakeMaybeSingleTransformBuilder(this._value);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(Map<String, dynamic>? value) onValue, {
    Function? onError,
  }) =>
      Future.value(_value).then(onValue, onError: onError);
}

MockSupabaseClient _buildMockSupabase({
  List<Map<String, dynamic>> alunosCadastrados = const [],
  List<Map<String, dynamic>> alocacoes = const [],
  List<Map<String, dynamic>>? turnos,
  List<Map<String, dynamic>>? insertedAlocacoes,
}) {
  final mockSupabase = MockSupabaseClient();
  final mockAuth = MockGoTrueClient();
  final mockUser = MockUser();
  final camposBuilder = MockSupabaseQueryBuilder();
  final profBuilder = MockSupabaseQueryBuilder();
  final supBuilder = MockSupabaseQueryBuilder();
  final freqBuilder = MockSupabaseQueryBuilder();
  final alocBuilder = MockSupabaseQueryBuilder();
  final turnosBuilder = MockSupabaseQueryBuilder();
  final usuariosBuilder = MockSupabaseQueryBuilder();

  when(() => mockUser.id).thenReturn('coord-1');
  when(() => mockAuth.currentUser).thenReturn(mockUser);
  when(() => mockSupabase.auth).thenReturn(mockAuth);

  final turnosData = turnos ??
      [
        {
          'id': 'turno-manha-1',
          'tipo': 'manha',
          'turnos_horarios': [
            {
              'dia_semana': 1,
              'hora_inicio': '07:00:00',
              'hora_fim': '13:00:00',
            },
          ],
        },
      ];

  when(() => mockSupabase.from('campos_estagio')).thenAnswer((_) => camposBuilder);
  when(() => camposBuilder.select()).thenAnswer(
    (_) => FakeFilterBuilder(
      singleValue: {
        'id': 'campo-123',
        'nome': 'Hospital Geral de Teste',
        'endereco': 'Rua Exemplo, 100',
      },
    ),
  );

  when(() => mockSupabase.from('professor_turmas')).thenAnswer((_) => profBuilder);
  when(() => profBuilder.select(any())).thenAnswer((_) => FakeFilterBuilder());

  when(() => mockSupabase.from('supervisor_campos')).thenAnswer((_) => supBuilder);
  when(() => supBuilder.select(any())).thenAnswer((_) => FakeFilterBuilder());

  when(() => mockSupabase.from('vw_percentual_frequencia')).thenAnswer((_) => freqBuilder);
  when(() => freqBuilder.select(any())).thenAnswer((_) => FakeFilterBuilder());

  when(() => mockSupabase.from('turnos')).thenAnswer((_) => turnosBuilder);
  when(() => turnosBuilder.select(any()))
      .thenAnswer((_) => FakeFilterBuilder(listValue: turnosData));

  when(() => mockSupabase.from('alocacoes_alunos')).thenAnswer((_) => alocBuilder);
  when(() => alocBuilder.select(any()))
      .thenAnswer((_) => FakeFilterBuilder(listValue: alocacoes));
  when(() => alocBuilder.insert(any())).thenAnswer((invocation) {
    final payload = Map<String, dynamic>.from(
      invocation.positionalArguments.first as Map,
    );
    insertedAlocacoes?.add(payload);
    return FakeFilterBuilder(listValue: [payload]);
  });

  when(() => mockSupabase.from('usuarios')).thenAnswer((_) => usuariosBuilder);
  when(() => usuariosBuilder.select()).thenAnswer(
    (_) => FakeFilterBuilder(listValue: alunosCadastrados),
  );

  return mockSupabase;
}

void main() {
  testWidgets(
      'Sem alocação mostra "Nenhum aluno alocado neste campo." e nenhum nome inventado',
      (WidgetTester tester) async {
    final mockSupabase = _buildMockSupabase();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoDetalhesScreen(
            campoId: 'campo-123',
            campoNome: 'Hospital Geral de Teste',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Detalhes do Campo'), findsOneWidget);
    expect(find.text('Hospital Geral de Teste'), findsOneWidget);
    expect(find.text('Alocar Aluno'), findsOneWidget);
    expect(find.text('Nenhum aluno alocado neste campo.'), findsOneWidget);

    // Nenhum dado inventado deve aparecer
    expect(find.textContaining('Aluno Teste QA'), findsNothing);
    expect(find.textContaining('Roberto Silva'), findsNothing);
    expect(find.textContaining('Ana Paula Santos'), findsNothing);
    expect(find.textContaining('HGF'), findsNothing);
    expect(find.textContaining('Carlos Souza'), findsNothing);
    expect(find.textContaining('Marina Luz'), findsNothing);
  });

  testWidgets('CampoDetalhesScreen abre modal de Alocar Aluno quando há alunos cadastrados',
      (WidgetTester tester) async {
    final mockSupabase = _buildMockSupabase(
      alunosCadastrados: [
        {
          'id': 'real-aluno-1',
          'nome': 'Beatriz Mendes',
          'cpf': '12345678901',
          'email': 'beatriz@sci.uece.br',
          'perfil': 'aluno',
          'ativo': true,
        },
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoDetalhesScreen(
            campoId: 'campo-123',
            campoNome: 'Hospital Geral de Teste',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    final botaoAlocar = find.text('Alocar Aluno');
    expect(botaoAlocar, findsOneWidget);

    await tester.tap(botaoAlocar);
    await tester.pumpAndSettle();

    expect(find.text('Alocar Aluno no Campo'), findsOneWidget);
    expect(find.text('Selecione o Aluno *'), findsOneWidget);
    expect(find.text('Turno de Estágio *'), findsOneWidget);
    expect(find.text('Data de Início do Estágio *'), findsOneWidget);
    expect(find.text('Confirmar Alocação'), findsOneWidget);
  });

  testWidgets(
      'Aluno com 2 alocações em turnos diferentes aparece em 2 linhas e exibe contagem de alunos e alocações',
      (WidgetTester tester) async {
    final mockSupabase = _buildMockSupabase(
      alocacoes: [
        {
          'id': 'aloc-1',
          'aluno_id': 'aluno-1',
          'data_inicio': '2026-12-22',
          'data_fim': null,
          'usuarios': {
            'id': 'aluno-1',
            'nome': 'Maria Souza',
            'cpf': '12345678901',
            'email': 'maria@sci.uece.br',
          },
          'turnos': {'tipo': 'manha'},
        },
        {
          'id': 'aloc-2',
          'aluno_id': 'aluno-1',
          'data_inicio': '2026-12-22',
          'data_fim': null,
          'usuarios': {
            'id': 'aluno-1',
            'nome': 'Maria Souza',
            'cpf': '12345678901',
            'email': 'maria@sci.uece.br',
          },
          'turnos': {'tipo': 'noite'},
        },
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoDetalhesScreen(
            campoId: 'campo-123',
            campoNome: 'Hospital Geral de Teste',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Maria Souza'), findsNWidgets(2));
    expect(find.textContaining('Manhã'), findsOneWidget);
    expect(find.textContaining('Noite'), findsOneWidget);
    expect(find.text('Alunos Alocados (1)'), findsOneWidget);
    expect(find.text('1 alunos, 2 alocações'), findsOneWidget);
  });

  testWidgets(
      'Diálogo de alocação lista só turnos com horário e envia turno_id sem inserir em turnos',
      (WidgetTester tester) async {
    final inseridos = <Map<String, dynamic>>[];
    final mockSupabase = _buildMockSupabase(
      alunosCadastrados: [
        {
          'id': 'real-aluno-1',
          'nome': 'Beatriz Mendes',
          'cpf': '12345678901',
          'email': 'beatriz@sci.uece.br',
          'perfil': 'aluno',
          'ativo': true,
        },
      ],
      turnos: [
        {
          'id': 't-noite',
          'tipo': 'noite',
          'turnos_horarios': [
            {'dia_semana': 1, 'hora_inicio': '19:00:00', 'hora_fim': '01:00:00'},
            {'dia_semana': 2, 'hora_inicio': '19:00:00', 'hora_fim': '01:00:00'},
            {'dia_semana': 3, 'hora_inicio': '19:00:00', 'hora_fim': '01:00:00'},
            {'dia_semana': 4, 'hora_inicio': '19:00:00', 'hora_fim': '01:00:00'},
            {'dia_semana': 5, 'hora_inicio': '19:00:00', 'hora_fim': '01:00:00'},
          ],
        },
        {
          'id': 't-sem-horario',
          'tipo': 'tarde',
          'turnos_horarios': <Map<String, dynamic>>[],
        },
      ],
      insertedAlocacoes: inseridos,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoDetalhesScreen(
            campoId: 'campo-123',
            campoNome: 'Hospital Geral de Teste',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Alocar Aluno'));
    await tester.pumpAndSettle();

    expect(find.text('Noite · seg a sex · 19:00–01:00'), findsOneWidget);
    expect(find.textContaining('Tarde'), findsNothing);
    expect(find.textContaining('Integral'), findsNothing);

    await tester.tap(find.text('Confirmar Alocação'));
    await tester.pumpAndSettle();

    expect(inseridos.length, equals(1));
    expect(inseridos.first['turno_id'], equals('t-noite'));
    expect(inseridos.first['aluno_id'], equals('real-aluno-1'));
  });

  testWidgets(
      'Diálogo de alocação desabilita Confirmar quando campo não tem turno com horário',
      (WidgetTester tester) async {
    final mockSupabase = _buildMockSupabase(
      alunosCadastrados: [
        {
          'id': 'real-aluno-1',
          'nome': 'Beatriz Mendes',
          'cpf': '12345678901',
          'email': 'beatriz@sci.uece.br',
          'perfil': 'aluno',
          'ativo': true,
        },
      ],
      turnos: [
        {
          'id': 't-vazio',
          'tipo': 'manha',
          'turnos_horarios': <Map<String, dynamic>>[],
        },
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoDetalhesScreen(
            campoId: 'campo-123',
            campoNome: 'Hospital Geral de Teste',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    await tester.tap(find.text('Alocar Aluno'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Este campo não tem turno com dias e horários. Edite o campo e cadastre os turnos antes de alocar.',
      ),
      findsOneWidget,
    );

    final btnFinder = find.widgetWithText(FilledButton, 'Confirmar Alocação');
    final btn = tester.widget<FilledButton>(btnFinder);
    expect(btn.onPressed, isNull);
  });
}
