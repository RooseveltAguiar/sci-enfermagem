import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:sci_app/presentation/screens/coordenacao/campo_form_screen.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}
class MockSupabaseQueryBuilder extends Mock implements SupabaseQueryBuilder {}
class MockGoTrueClient extends Mock implements GoTrueClient {}
class MockUser extends Mock implements User {}
class MockPostgrestFilterBuilder extends Mock implements PostgrestFilterBuilder<List<Map<String, dynamic>>> {}
class MockPostgrestTransformBuilder extends Mock implements PostgrestTransformBuilder<Map<String, dynamic>?> {}
class MockPostgrestMapTransformBuilder extends Mock implements PostgrestTransformBuilder<Map<String, dynamic>> {}

void _stubAwait(
  MockPostgrestFilterBuilder builder, {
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

  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  setUp(() {
    mockSupabase = MockSupabaseClient();
  });

  testWidgets('CampoFormScreen exibe formulário no modo criar', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: CampoFormScreen(
            modo: 'criar',
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.byType(CampoFormScreen), findsOneWidget);
    expect(find.text('Novo Campo'), findsOneWidget);
  });

  testWidgets('CampoFormScreen exercita caminho de sucesso do modo editar com mock de Supabase', (tester) async {
    final mockCamposBuilder = MockSupabaseQueryBuilder();
    final mockCamposFilter = MockPostgrestFilterBuilder();
    final mockCamposSingle = MockPostgrestTransformBuilder();

    final mockTurnosBuilder = MockSupabaseQueryBuilder();
    final mockTurnosFilter = MockPostgrestFilterBuilder();

    // 1. Stub campos_estagio
    when(() => mockSupabase.from('campos_estagio')).thenAnswer((_) => mockCamposBuilder);
    when(() => mockCamposBuilder.select('*')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.eq('id', 'campo-123')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.maybeSingle()).thenAnswer((_) => mockCamposSingle);
    when(() => mockCamposSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({
        'id': 'campo-123',
        'nome': 'Hospital Santa Casa',
        'endereco': 'Rua Flores, 123',
        'latitude': -3.7500,
        'longitude': -38.5200,
        'raio_metros': 200,
        'ativo': true,
      }));
    });

    // 2. Stub turnos + turnos_horarios
    when(() => mockSupabase.from('turnos')).thenAnswer((_) => mockTurnosBuilder);
    when(() => mockTurnosBuilder.select('*, turnos_horarios(*)')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.eq('campo_id', 'campo-123')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.isFilter(any(), any())).thenAnswer((_) => mockTurnosFilter);
    _stubAwait(mockTurnosFilter, value: [
      {
        'id': 't-1',
        'campo_id': 'campo-123',
        'tipo': 'manha',
        'turnos_horarios': [
          {
            'dia_semana': 1,
            'hora_inicio': '07:00',
            'hora_fim': '13:00',
          }
        ]
      }
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoFormScreen(
            modo: 'editar',
            campoId: 'campo-123',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.byType(CampoFormScreen), findsOneWidget);
    expect(find.text('Editar Campo'), findsOneWidget);
    expect(find.text('Hospital Santa Casa'), findsOneWidget);
  });

  testWidgets('Desmarcar dia ativo gera update de deleted_at em turnos_horarios ao salvar', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final mockAuth = MockGoTrueClient();
    final mockUser = MockUser();
    final mockCamposBuilder = MockSupabaseQueryBuilder();
    final mockCamposFilter = MockPostgrestFilterBuilder();
    final mockCamposSingle = MockPostgrestTransformBuilder();
    final mockCamposUpdateFilter = MockPostgrestFilterBuilder();

    final mockTurnosBuilder = MockSupabaseQueryBuilder();
    final mockTurnosFilter = MockPostgrestFilterBuilder();
    final mockTurnosUpsertFilter = MockPostgrestFilterBuilder();
    final mockTurnosUpsertSingle = MockPostgrestMapTransformBuilder();

    final mockHorariosBuilder = MockSupabaseQueryBuilder();
    final mockHorariosSelectFilter = MockPostgrestFilterBuilder();
    final mockHorariosMaybeSingle = MockPostgrestTransformBuilder();
    final mockHorariosUpdateFilter = MockPostgrestFilterBuilder();
    final mockHorariosInsertFilter = MockPostgrestFilterBuilder();

    final updatesHorarios = <Map<String, dynamic>>[];

    when(() => mockUser.id).thenReturn('coord-1');
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockSupabase.auth).thenReturn(mockAuth);

    when(() => mockSupabase.from('campos_estagio')).thenAnswer((_) => mockCamposBuilder);
    when(() => mockCamposBuilder.select('*')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.eq('id', 'campo-123')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.isFilter(any(), any())).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.order(any(), ascending: any(named: 'ascending')))
        .thenAnswer((_) => mockCamposFilter);
    _stubAwait(mockCamposFilter, value: const []);
    when(() => mockCamposFilter.maybeSingle()).thenAnswer((_) => mockCamposSingle);
    when(() => mockCamposSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({
        'id': 'campo-123',
        'nome': 'Hospital Santa Casa',
        'endereco': 'Rua Flores, 123',
        'latitude': -3.7500,
        'longitude': -38.5200,
        'raio_metros': 200,
        'ativo': true,
      }));
    });
    when(() => mockCamposBuilder.update(any())).thenAnswer((_) => mockCamposUpdateFilter);
    when(() => mockCamposUpdateFilter.eq(any(), any())).thenAnswer((_) => mockCamposUpdateFilter);
    _stubAwait(mockCamposUpdateFilter, value: const []);

    when(() => mockSupabase.from('turnos')).thenAnswer((_) => mockTurnosBuilder);
    when(() => mockTurnosBuilder.select('*, turnos_horarios(*)')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.eq('campo_id', 'campo-123')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.isFilter(any(), any())).thenAnswer((_) => mockTurnosFilter);
    _stubAwait(mockTurnosFilter, value: [
      {
        'id': 't-1',
        'campo_id': 'campo-123',
        'tipo': 'manha',
        'turnos_horarios': [
          {'id': 'th-1', 'dia_semana': 1, 'hora_inicio': '07:00', 'hora_fim': '13:00'},
          {'id': 'th-2', 'dia_semana': 2, 'hora_inicio': '07:00', 'hora_fim': '13:00'},
        ],
      }
    ]);
    when(() => mockTurnosBuilder.upsert(any())).thenAnswer((_) => mockTurnosUpsertFilter);
    when(() => mockTurnosUpsertFilter.select('id')).thenAnswer((_) => mockTurnosUpsertFilter);
    when(() => mockTurnosUpsertFilter.single()).thenAnswer((_) => mockTurnosUpsertSingle);
    when(() => mockTurnosUpsertSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({'id': 't-1'}));
    });

    when(() => mockSupabase.from('turnos_horarios')).thenAnswer((_) => mockHorariosBuilder);
    when(() => mockHorariosBuilder.select('id')).thenAnswer((_) => mockHorariosSelectFilter);
    when(() => mockHorariosSelectFilter.eq('turno_id', 't-1')).thenAnswer((_) => mockHorariosSelectFilter);
    int? ultimoDia;
    when(() => mockHorariosSelectFilter.eq('dia_semana', any())).thenAnswer((inv) {
      ultimoDia = inv.positionalArguments[1] as int;
      return mockHorariosSelectFilter;
    });
    when(() => mockHorariosSelectFilter.isFilter('deleted_at', null)).thenAnswer((_) => mockHorariosSelectFilter);
    when(() => mockHorariosSelectFilter.maybeSingle()).thenAnswer((_) => mockHorariosMaybeSingle);
    when(() => mockHorariosMaybeSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      final val = ultimoDia == 1
          ? {'id': 'th-1'}
          : (ultimoDia == 2 ? {'id': 'th-2'} : null);
      return Future<dynamic>.value(onValue(val));
    });
    when(() => mockHorariosBuilder.update(any())).thenAnswer((inv) {
      updatesHorarios.add(Map<String, dynamic>.from(inv.positionalArguments.first as Map));
      return mockHorariosUpdateFilter;
    });
    when(() => mockHorariosUpdateFilter.eq(any(), any())).thenAnswer((_) => mockHorariosUpdateFilter);
    _stubAwait(mockHorariosUpdateFilter, value: const []);
    when(() => mockHorariosBuilder.insert(any())).thenAnswer((_) => mockHorariosInsertFilter);
    _stubAwait(mockHorariosInsertFilter, value: const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoFormScreen(
            modo: 'editar',
            campoId: 'campo-123',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Desmarca Segunda-feira (1º switch do turno, pois o Switch de "Campo Ativo" vem antes)
    final switches = find.byType(Switch);
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SALVAR CAMPO E HORÁRIOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final softDeletes = updatesHorarios.where((u) => u.containsKey('deleted_at')).toList();
    expect(softDeletes.length, equals(1));
    expect(softDeletes.first['deleted_at'], isNotNull);
    expect(softDeletes.first['updated_by'], equals('coord-1'));
  });

  testWidgets(
      'Turno existente sem nenhum dia marcado e com alocação vigente bloqueia salvamento antes do update de campos_estagio',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final mockAuth = MockGoTrueClient();
    final mockUser = MockUser();
    final mockCamposBuilder = MockSupabaseQueryBuilder();
    final mockCamposFilter = MockPostgrestFilterBuilder();
    final mockCamposSingle = MockPostgrestTransformBuilder();

    final mockTurnosBuilder = MockSupabaseQueryBuilder();
    final mockTurnosFilter = MockPostgrestFilterBuilder();

    final mockAlocBuilder = MockSupabaseQueryBuilder();
    final mockAlocFilter = MockPostgrestFilterBuilder();

    when(() => mockUser.id).thenReturn('coord-1');
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockSupabase.auth).thenReturn(mockAuth);

    when(() => mockSupabase.from('campos_estagio')).thenAnswer((_) => mockCamposBuilder);
    when(() => mockCamposBuilder.select('*')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.eq('id', 'campo-123')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.maybeSingle()).thenAnswer((_) => mockCamposSingle);
    when(() => mockCamposSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({
        'id': 'campo-123',
        'nome': 'Hospital Santa Casa',
        'endereco': 'Rua Flores, 123',
        'latitude': -3.7500,
        'longitude': -38.5200,
        'raio_metros': 200,
        'ativo': true,
      }));
    });

    when(() => mockSupabase.from('turnos')).thenAnswer((_) => mockTurnosBuilder);
    when(() => mockTurnosBuilder.select('*, turnos_horarios(*)')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.eq('campo_id', 'campo-123')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.isFilter(any(), any())).thenAnswer((_) => mockTurnosFilter);
    _stubAwait(mockTurnosFilter, value: [
      {
        'id': 't-1',
        'campo_id': 'campo-123',
        'tipo': 'manha',
        'turnos_horarios': [
          {'id': 'th-1', 'dia_semana': 1, 'hora_inicio': '07:00', 'hora_fim': '13:00'},
        ],
      },
      {
        'id': 't-2',
        'campo_id': 'campo-123',
        'tipo': 'noite',
        'turnos_horarios': [
          {'id': 'th-2', 'dia_semana': 1, 'hora_inicio': '19:00', 'hora_fim': '01:00'},
        ],
      },
    ]);

    when(() => mockSupabase.from('alocacoes_alunos')).thenAnswer((_) => mockAlocBuilder);
    when(() => mockAlocBuilder.select('id')).thenAnswer((_) => mockAlocFilter);
    when(() => mockAlocFilter.eq('turno_id', 't-2')).thenAnswer((_) => mockAlocFilter);
    when(() => mockAlocFilter.isFilter('deleted_at', null)).thenAnswer((_) => mockAlocFilter);
    when(() => mockAlocFilter.or(any())).thenAnswer((_) => mockAlocFilter);
    when(() => mockAlocFilter.limit(1)).thenAnswer((_) => mockAlocFilter);
    _stubAwait(mockAlocFilter, value: [
      {'id': 'aloc-1'},
    ]);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoFormScreen(
            modo: 'editar',
            campoId: 'campo-123',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Índice 0: Campo Ativo; 1..7: t-1 (Segunda=1); 8..14: t-2 (Segunda=8)
    await tester.tap(find.byType(Switch).at(8));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SALVAR CAMPO E HORÁRIOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('tem alunos alocados e precisa de pelo menos um dia marcado'),
      findsOneWidget,
    );
    verifyNever(() => mockCamposBuilder.update(any()));
  });

  testWidgets(
      'Ordem de gravação de horários: marcados são gravados antes dos desmarcados',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final mockAuth = MockGoTrueClient();
    final mockUser = MockUser();
    final mockCamposBuilder = MockSupabaseQueryBuilder();
    final mockCamposFilter = MockPostgrestFilterBuilder();
    final mockCamposSingle = MockPostgrestTransformBuilder();
    final mockCamposUpdateFilter = MockPostgrestFilterBuilder();

    final mockTurnosBuilder = MockSupabaseQueryBuilder();
    final mockTurnosFilter = MockPostgrestFilterBuilder();
    final mockTurnosUpsertFilter = MockPostgrestFilterBuilder();
    final mockTurnosUpsertSingle = MockPostgrestMapTransformBuilder();

    final mockHorariosBuilder = MockSupabaseQueryBuilder();
    final mockHorariosSelectFilter = MockPostgrestFilterBuilder();
    final mockHorariosMaybeSingle = MockPostgrestTransformBuilder();
    final mockHorariosUpdateFilter = MockPostgrestFilterBuilder();
    final mockHorariosInsertFilter = MockPostgrestFilterBuilder();

    final operacoes = <String>[];

    when(() => mockUser.id).thenReturn('coord-1');
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockSupabase.auth).thenReturn(mockAuth);

    when(() => mockSupabase.from('campos_estagio')).thenAnswer((_) => mockCamposBuilder);
    when(() => mockCamposBuilder.select('*')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.eq('id', 'campo-123')).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.isFilter(any(), any())).thenAnswer((_) => mockCamposFilter);
    when(() => mockCamposFilter.order(any(), ascending: any(named: 'ascending')))
        .thenAnswer((_) => mockCamposFilter);
    _stubAwait(mockCamposFilter, value: const []);
    when(() => mockCamposFilter.maybeSingle()).thenAnswer((_) => mockCamposSingle);
    when(() => mockCamposSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({
        'id': 'campo-123',
        'nome': 'Hospital Santa Casa',
        'endereco': 'Rua Flores, 123',
        'latitude': -3.7500,
        'longitude': -38.5200,
        'raio_metros': 200,
        'ativo': true,
      }));
    });
    when(() => mockCamposBuilder.update(any())).thenAnswer((_) => mockCamposUpdateFilter);
    when(() => mockCamposUpdateFilter.eq(any(), any())).thenAnswer((_) => mockCamposUpdateFilter);
    _stubAwait(mockCamposUpdateFilter, value: const []);

    when(() => mockSupabase.from('turnos')).thenAnswer((_) => mockTurnosBuilder);
    when(() => mockTurnosBuilder.select('*, turnos_horarios(*)')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.eq('campo_id', 'campo-123')).thenAnswer((_) => mockTurnosFilter);
    when(() => mockTurnosFilter.isFilter(any(), any())).thenAnswer((_) => mockTurnosFilter);
    _stubAwait(mockTurnosFilter, value: [
      {
        'id': 't-1',
        'campo_id': 'campo-123',
        'tipo': 'manha',
        'turnos_horarios': [
          {'id': 'th-1', 'dia_semana': 1, 'hora_inicio': '07:00', 'hora_fim': '13:00'},
        ],
      }
    ]);
    when(() => mockTurnosBuilder.upsert(any())).thenAnswer((_) => mockTurnosUpsertFilter);
    when(() => mockTurnosUpsertFilter.select('id')).thenAnswer((_) => mockTurnosUpsertFilter);
    when(() => mockTurnosUpsertFilter.single()).thenAnswer((_) => mockTurnosUpsertSingle);
    when(() => mockTurnosUpsertSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      return Future<dynamic>.value(onValue({'id': 't-1'}));
    });

    when(() => mockSupabase.from('turnos_horarios')).thenAnswer((_) => mockHorariosBuilder);
    when(() => mockHorariosBuilder.select('id')).thenAnswer((_) => mockHorariosSelectFilter);
    when(() => mockHorariosSelectFilter.eq('turno_id', 't-1')).thenAnswer((_) => mockHorariosSelectFilter);
    int? ultimoDia;
    when(() => mockHorariosSelectFilter.eq('dia_semana', any())).thenAnswer((inv) {
      ultimoDia = inv.positionalArguments[1] as int;
      return mockHorariosSelectFilter;
    });
    when(() => mockHorariosSelectFilter.isFilter('deleted_at', null)).thenAnswer((_) => mockHorariosSelectFilter);
    when(() => mockHorariosSelectFilter.maybeSingle()).thenAnswer((_) => mockHorariosMaybeSingle);
    when(() => mockHorariosMaybeSingle.then<dynamic>(any(), onError: any(named: 'onError')))
        .thenAnswer((invocation) {
      final onValue = invocation.positionalArguments[0] as Function;
      final val = ultimoDia == 1 ? {'id': 'th-1'} : null;
      return Future<dynamic>.value(onValue(val));
    });
    when(() => mockHorariosBuilder.insert(any())).thenAnswer((inv) {
      final payload = Map<String, dynamic>.from(inv.positionalArguments.first as Map);
      operacoes.add('insert:${payload['dia_semana']}');
      return mockHorariosInsertFilter;
    });
    _stubAwait(mockHorariosInsertFilter, value: const []);
    when(() => mockHorariosBuilder.update(any())).thenAnswer((inv) {
      final payload = Map<String, dynamic>.from(inv.positionalArguments.first as Map);
      if (payload.containsKey('deleted_at')) {
        operacoes.add('delete:th-1');
      }
      return mockHorariosUpdateFilter;
    });
    when(() => mockHorariosUpdateFilter.eq(any(), any())).thenAnswer((_) => mockHorariosUpdateFilter);
    _stubAwait(mockHorariosUpdateFilter, value: const []);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: CampoFormScreen(
            modo: 'editar',
            campoId: 'campo-123',
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Índice 0: Campo Ativo; 1: Segunda (desmarca); 6: Sábado (marca)
    final switches = find.byType(Switch);
    await tester.tap(switches.at(1));
    await tester.pumpAndSettle();
    await tester.tap(switches.at(6));
    await tester.pumpAndSettle();

    await tester.tap(find.text('SALVAR CAMPO E HORÁRIOS'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salvar'));
    await tester.pumpAndSettle();

    final idxInsert = operacoes.indexOf('insert:6');
    final idxDelete = operacoes.indexOf('delete:th-1');
    expect(idxInsert, greaterThanOrEqualTo(0));
    expect(idxDelete, greaterThanOrEqualTo(0));
    expect(idxInsert, lessThan(idxDelete));
  });
}
