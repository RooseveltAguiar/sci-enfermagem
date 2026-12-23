// test/providers/professor_turmas_provider_test.dart

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:sci_app/providers/auth_provider.dart';
import 'package:sci_app/providers/professor_turmas_provider.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class MockUser extends Mock implements User {}

class MockSupabaseQueryBuilder extends Mock implements SupabaseQueryBuilder {}

class MockPostgrestSelectBuilder extends Mock
    implements PostgrestFilterBuilder<List<Map<String, dynamic>>> {}

void _stubAwaitSelect(
  MockPostgrestSelectBuilder builder, {
  List<Map<String, dynamic>> value = const [],
}) {
  when(() => builder.then<dynamic>(any(), onError: any(named: 'onError')))
      .thenAnswer((invocation) {
    final onValue = invocation.positionalArguments[0] as Function;
    return Future<dynamic>.value(onValue(value));
  });
}

void main() {
  late MockSupabaseClient mockSupabase;
  late MockGoTrueClient mockAuth;
  late MockUser mockUser;

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    mockSupabase = MockSupabaseClient();
    mockAuth = MockGoTrueClient();
    mockUser = MockUser();

    when(() => mockSupabase.auth).thenReturn(mockAuth);
  });

  ProviderContainer buildContainer() {
    final container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  group('AlunoTurmaResumo', () {
    test('instanciação e propriedades com e sem campos opcionais', () {
      final a1 = AlunoTurmaResumo(
        alunoId: 'aluno-1',
        nome: 'João Silva',
        cpf: '111.111.111-11',
        turnoTipo: 'manhã',
        campoNome: 'Hospital A',
      );
      expect(a1.alunoId, 'aluno-1');
      expect(a1.nome, 'João Silva');
      expect(a1.cpf, '111.111.111-11');
      expect(a1.turnoTipo, 'manhã');
      expect(a1.campoNome, 'Hospital A');

      final a2 = AlunoTurmaResumo(
        alunoId: 'aluno-2',
        nome: 'Maria Souza',
        cpf: '222.222.222-22',
      );
      expect(a2.turnoTipo, isNull);
      expect(a2.campoNome, isNull);
    });
  });

  group('alunosDoProfessorProvider', () {
    test('retorna lista vazia quando usuário logado é null', () async {
      when(() => mockAuth.currentUser).thenReturn(null);

      final container = buildContainer();
      final alunos = await container.read(alunosDoProfessorProvider.future);
      expect(alunos, isEmpty);
    });

    test('consulta alocacoes_alunos (sem turmas(), sem professor_turmas), deduplica e ordena alfabeticamente', () async {
      when(() => mockUser.id).thenReturn('prof-123');
      when(() => mockAuth.currentUser).thenReturn(mockUser);

      final mockQueryBuilder = MockSupabaseQueryBuilder();
      final mockSelectBuilder = MockPostgrestSelectBuilder();

      when(() => mockSupabase.from('alocacoes_alunos')).thenAnswer((_) => mockQueryBuilder);
      when(() => mockQueryBuilder.select(any())).thenAnswer((_) => mockSelectBuilder);
      when(() => mockSelectBuilder.isFilter('deleted_at', null))
          .thenAnswer((_) => mockSelectBuilder);
      when(() => mockSelectBuilder.lte('data_inicio', any()))
          .thenAnswer((_) => mockSelectBuilder);
      when(() => mockSelectBuilder.or(any()))
          .thenAnswer((_) => mockSelectBuilder);

      final mockResponse = [
        // Incompleto: ignorado
        {'aluno_id': null, 'usuarios': {'nome': 'X'}},
        {'aluno_id': 'a-sem-usuario', 'usuarios': null},
        // Zélia
        {
          'aluno_id': 'a-ze',
          'campo_id': 'c-1',
          'campos_estagio': {'id': 'c-1', 'nome': 'Hospital D'},
          'turnos': {'tipo': 'manhã'},
          'usuarios': {'nome': 'Zélia Souza', 'cpf': '999.999.999-99'},
        },
        // Sem nome/cpf -> fallbacks
        {
          'aluno_id': 'a-anonimo',
          'campo_id': 'c-2',
          'campos_estagio': {'id': 'c-2', 'nome': 'Hospital B'},
          'turnos': {'tipo': 'tarde'},
          'usuarios': {'nome': null, 'cpf': null},
        },
        // Carlos
        {
          'aluno_id': 'a-carlos',
          'campo_id': 'c-3',
          'campos_estagio': {'id': 'c-3', 'nome': 'Hospital E'},
          'turnos': {'tipo': 'integral'},
          'usuarios': {'nome': 'Carlos Eduardo', 'cpf': '333.333.333-33'},
        },
        // Duplicado de Zélia
        {
          'aluno_id': 'a-ze',
          'campo_id': 'c-3',
          'campos_estagio': {'id': 'c-3', 'nome': 'Hospital E'},
          'turnos': {'tipo': 'tarde'},
          'usuarios': {'nome': 'Zélia Souza', 'cpf': '999.999.999-99'},
        },
      ];

      _stubAwaitSelect(mockSelectBuilder, value: mockResponse);

      final container = buildContainer();
      final alunos = await container.read(alunosDoProfessorProvider.future);

      verifyNever(() => mockSupabase.from('professor_turmas'));
      final selectCols = verify(() => mockQueryBuilder.select(captureAny())).captured.single as String;
      expect(selectCols, isNot(contains('turmas(')));

      expect(alunos.length, 3);
      expect(alunos[0].alunoId, 'a-anonimo');
      expect(alunos[0].nome, 'Aluno a-anonimo');
      expect(alunos[0].cpf, '');
      expect(alunos[1].alunoId, 'a-carlos');
      expect(alunos[1].nome, 'Carlos Eduardo');
      expect(alunos[1].campoNome, 'Hospital E');
      expect(alunos[2].alunoId, 'a-ze');
      expect(alunos[2].nome, 'Zélia Souza');
      expect(alunos[2].turnoTipo, 'tarde');
    });
  });
}
