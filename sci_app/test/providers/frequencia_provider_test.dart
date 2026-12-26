import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:sci_app/providers/frequencia_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}
class MockSupabaseQueryBuilder extends Mock implements SupabaseQueryBuilder {}
class MockGoTrueClient extends Mock implements GoTrueClient {}
class MockUser extends Mock implements User {}

class MockPostgrestRpcBuilder extends Mock
    implements PostgrestFilterBuilder<dynamic> {}

class FakeFreqFilterBuilder extends Fake
    implements PostgrestFilterBuilder<List<Map<String, dynamic>>> {
  final List<Map<String, dynamic>> _listValue;
  final Map<String, dynamic>? _singleValue;

  FakeFreqFilterBuilder({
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
      this;

  @override
  PostgrestTransformBuilder<List<Map<String, dynamic>>> limit(
    int count, {
    String? referencedTable,
  }) =>
      this;

  @override
  PostgrestTransformBuilder<Map<String, dynamic>?> maybeSingle() =>
      FakeFreqMaybeSingleBuilder(_singleValue);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(List<Map<String, dynamic>> value) onValue, {
    Function? onError,
  }) =>
      Future.value(_listValue).then(onValue, onError: onError);
}

class FakeFreqMaybeSingleBuilder extends Fake
    implements PostgrestTransformBuilder<Map<String, dynamic>?> {
  final Map<String, dynamic>? _value;
  FakeFreqMaybeSingleBuilder(this._value);

  @override
  Future<R> then<R>(
    FutureOr<R> Function(Map<String, dynamic>? value) onValue, {
    Function? onError,
  }) =>
      Future.value(_value).then(onValue, onError: onError);
}

void _stubAwaitRpc(MockPostgrestRpcBuilder builder, {dynamic value}) {
  when(() => builder.then<dynamic>(any(), onError: any(named: 'onError')))
      .thenAnswer((invocation) {
    final onValue = invocation.positionalArguments[0] as Function;
    return Future<dynamic>.value(onValue(value));
  });
}

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  group('Frequencia Model & Checkout (Sprint 10)', () {
    test('Frequencia.fromJson carrega corretamente os campos de checkout', () {
      final json = {
        'id': 'freq-123',
        'aluno_id': 'aluno-001',
        'nome_aluno': 'Maria Silva',
        'data_registro': '2026-08-21',
        'status': 'pendente_validacao',
        'lat_registro': -3.73,
        'lng_registro': -38.52,
        'gps_disponivel': true,
        'mock_location_detectado': false,
        'lat_saida': -3.7319,
        'lng_saida': -38.5267,
        'timestamp_entrada_cliente': '2026-08-21T07:00:00.000',
        'timestamp_saida_cliente': '2026-08-21T13:00:00.000',
        'gps_saida_disponivel': true,
        'distancia_saida_metros': 12.5,
        'mock_location_saida_detectado': false,
        'velocidade_saida_ms': 0.1,
        'altitude_saida_metros': 15.0,
        'horas_trabalhadas': 6.0,
        'nivel_confianca_gps_saida': 1,
      };

      final freq = Frequencia.fromJson(json);

      expect(freq.id, equals('freq-123'));
      expect(freq.alunoId, equals('aluno-001'));
      expect(freq.latSaida, equals(-3.7319));
      expect(freq.lngSaida, equals(-38.5267));
      expect(freq.timestampEntradaCliente, equals('2026-08-21T07:00:00.000'));
      expect(freq.timestampSaidaCliente, equals('2026-08-21T13:00:00.000'));
      expect(freq.gpsSaidaDisponivel, isTrue);
      expect(freq.distanciaSaidaMetros, equals(12.5));
      expect(freq.horasTrabalhadas, equals(6.0));
      expect(freq.nivelConfiancaGpsSaida, equals(1));
    });

    test('EstadoJornadaHoje calcula horas decorridas corretamente', () {
      final entrada =
          DateTime.now().subtract(const Duration(hours: 6, minutes: 30));
      final estado = EstadoJornadaHoje(
        status: StatusJornada.emCampo,
        horaEntrada: entrada,
        horasEmCampo: 6.5,
      );

      expect(estado.status, equals(StatusJornada.emCampo));
      expect(estado.horasEmCampo, equals(6.5));
    });
  });

  group('FrequenciaNotifier.ratificarAbono', () {
    test('chama rpc fn_ratificar_abono com p_decisao ratificado', () async {
      final mockSupabase = MockSupabaseClient();
      final mockRpcBuilder = MockPostgrestRpcBuilder();

      when(() => mockSupabase.rpc('fn_ratificar_abono',
              params: any(named: 'params')))
          .thenAnswer((_) => mockRpcBuilder);
      _stubAwaitRpc(mockRpcBuilder, value: 'rat-001');

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
      addTearDown(container.dispose);

      final notifier = FrequenciaNotifier(container.read(providerRefHelper));
      await notifier.ratificarAbono('freq-abc');

      verify(() => mockSupabase.rpc('fn_ratificar_abono', params: {
            'p_frequencia_id': 'freq-abc',
            'p_decisao': 'ratificado',
          })).called(1);
    });
  });

  group('FrequenciaNotifier.rejeitarFrequencia (Pacote 07)', () {
    test(
        'chama rpc fn_rejeitar_frequencia com p_frequencia_id e p_justificativa e nao toca em rejeicoes',
        () async {
      final mockSupabase = MockSupabaseClient();
      final mockRpcBuilder = MockPostgrestRpcBuilder();

      when(() => mockSupabase.rpc('fn_rejeitar_frequencia',
              params: any(named: 'params')))
          .thenAnswer((_) => mockRpcBuilder);
      _stubAwaitRpc(mockRpcBuilder, value: 'rej-001');

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
      addTearDown(container.dispose);

      final notifier = FrequenciaNotifier(container.read(providerRefHelper));
      await notifier.rejeitarFrequencia(
        'freq-abc',
        '  Justificativa valida com mais de vinte caracteres  ',
      );

      verify(() => mockSupabase.rpc('fn_rejeitar_frequencia', params: {
            'p_frequencia_id': 'freq-abc',
            'p_justificativa':
                'Justificativa valida com mais de vinte caracteres',
          })).called(1);
      verifyNever(() => mockSupabase.from('rejeicoes'));
    });

    test('repassa erro do servidor sem falso sucesso', () async {
      final mockSupabase = MockSupabaseClient();

      when(() => mockSupabase.rpc('fn_rejeitar_frequencia',
              params: any(named: 'params')))
          .thenThrow(
        const PostgrestException(
          message:
              'SCI: a justificativa precisa de pelo menos 20 caracteres.',
        ),
      );

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
      addTearDown(container.dispose);

      final notifier = FrequenciaNotifier(container.read(providerRefHelper));
      await expectLater(
        () => notifier.rejeitarFrequencia('freq-abc', 'curta'),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            contains('20 caracteres'),
          ),
        ),
      );
      verifyNever(() => mockSupabase.from('rejeicoes'));
    });
  });

  group('formatarTimestampFortaleza e campos servidor (Pacote 07)', () {
    test('converte timestamp UTC para America/Fortaleza dd/MM/yyyy HH:mm:ss',
        () {
      expect(
        formatarTimestampFortaleza('2026-12-23T02:10:21.449+00:00'),
        equals('22/12/2026 23:10:21'),
      );
      expect(formatarTimestampFortaleza('2026-12-22'), isNull);
      expect(formatarTimestampFortaleza(null), isNull);
    });

    test('Frequencia.fromJson carrega timestamp_servidor e timestamp_saida_servidor',
        () {
      final freq = Frequencia.fromJson({
        'id': 'freq-srv',
        'aluno_id': 'aluno-001',
        'data_registro': '2026-12-22',
        'status': 'pendente_validacao',
        'gps_disponivel': true,
        'mock_location_detectado': false,
        'timestamp_servidor': '2026-12-23T02:10:21.449+00:00',
        'timestamp_saida_servidor': '2026-12-23T04:15:30.000+00:00',
      });

      expect(freq.timestampServidor, equals('2026-12-23T02:10:21.449+00:00'));
      expect(
        freq.timestampSaidaServidor,
        equals('2026-12-23T04:15:30.000+00:00'),
      );
    });
  });

  group('frequenciaHojeProvider e fn_jornada_aberta_aluno (Pacote 08)', () {
    test(
        'chama fn_jornada_aberta_aluno quando não há registro de hoje e devolve emCampo',
        () async {
      final mockSupabase = MockSupabaseClient();
      final mockAuth = MockGoTrueClient();
      final mockUser = MockUser();
      final mockFreqBuilder = MockSupabaseQueryBuilder();
      final mockRpcBuilder = MockPostgrestRpcBuilder();

      when(() => mockUser.id).thenReturn('aluno-1');
      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockSupabase.auth).thenReturn(mockAuth);

      var selectCount = 0;
      when(() => mockSupabase.from('frequencias')).thenAnswer((_) => mockFreqBuilder);
      when(() => mockFreqBuilder.select(any())).thenAnswer((_) {
        selectCount++;
        if (selectCount == 1) {
          return FakeFreqFilterBuilder(listValue: const []);
        }
        return FakeFreqFilterBuilder(
          singleValue: {
            'id': 'freq-ontem-noite',
            'aluno_id': 'aluno-1',
            'data_registro': '2026-12-25',
            'status': 'pendente_validacao',
            'gps_disponivel': true,
            'mock_location_detectado': false,
            'timestamp_servidor': '2026-12-25T22:00:00.000+00:00',
            'turnos': {'tipo': 'noite'},
          },
        );
      });

      when(() => mockSupabase.rpc('fn_jornada_aberta_aluno'))
          .thenAnswer((_) => mockRpcBuilder);
      _stubAwaitRpc(mockRpcBuilder, value: 'freq-ontem-noite');

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
      addTearDown(container.dispose);

      final estado = await container.read(frequenciaHojeProvider.future);
      expect(estado.status, equals(StatusJornada.emCampo));
      expect(estado.frequenciaAtual?.id, equals('freq-ontem-noite'));
      verify(() => mockSupabase.rpc('fn_jornada_aberta_aluno')).called(1);
    });

    test(
        'consulta fn_jornada_aberta_aluno quando registro de hoje já está finalizado e retorna jornada aberta anterior',
        () async {
      final mockSupabase = MockSupabaseClient();
      final mockAuth = MockGoTrueClient();
      final mockUser = MockUser();
      final mockFreqBuilder = MockSupabaseQueryBuilder();
      final mockRpcBuilder = MockPostgrestRpcBuilder();

      when(() => mockUser.id).thenReturn('aluno-1');
      when(() => mockAuth.currentUser).thenReturn(mockUser);
      when(() => mockSupabase.auth).thenReturn(mockAuth);

      var selectCount = 0;
      when(() => mockSupabase.from('frequencias')).thenAnswer((_) => mockFreqBuilder);
      when(() => mockFreqBuilder.select(any())).thenAnswer((_) {
        selectCount++;
        if (selectCount == 1) {
          return FakeFreqFilterBuilder(
            listValue: [
              {
                'id': 'freq-hoje-fin',
                'aluno_id': 'aluno-1',
                'data_registro': '2026-12-26',
                'status': 'pendente_validacao',
                'gps_disponivel': true,
                'mock_location_detectado': false,
                'timestamp_servidor': '2026-12-26T10:00:00.000+00:00',
                'timestamp_saida_servidor': '2026-12-26T16:00:00.000+00:00',
              },
            ],
          );
        }
        return FakeFreqFilterBuilder(
          singleValue: {
            'id': 'freq-noite-aberta',
            'aluno_id': 'aluno-1',
            'data_registro': '2026-12-25',
            'status': 'pendente_validacao',
            'gps_disponivel': true,
            'mock_location_detectado': false,
            'timestamp_servidor': '2026-12-25T22:00:00.000+00:00',
            'turnos': {'tipo': 'noite'},
          },
        );
      });

      when(() => mockSupabase.rpc('fn_jornada_aberta_aluno'))
          .thenAnswer((_) => mockRpcBuilder);
      _stubAwaitRpc(mockRpcBuilder, value: 'freq-noite-aberta');

      final container = ProviderContainer(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
      );
      addTearDown(container.dispose);

      final estado = await container.read(frequenciaHojeProvider.future);
      expect(estado.status, equals(StatusJornada.emCampo));
      expect(estado.frequenciaAtual?.id, equals('freq-noite-aberta'));
      verify(() => mockSupabase.rpc('fn_jornada_aberta_aluno')).called(1);
    });
  });
}

final providerRefHelper = Provider<Ref>((ref) => ref);
