import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:sci_app/presentation/screens/atividades/validar_atividade_detalhe_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}
class MockGoTrueClient extends Mock implements GoTrueClient {}
class MockUser extends Mock implements User {}
class MockSupabaseQueryBuilder extends Mock implements SupabaseQueryBuilder {}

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
  PostgrestFilterBuilder<List<Map<String, dynamic>>> inFilter(String column, List values) => this;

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
  PostgrestTransformBuilder<List<Map<String, dynamic>>> select([String columns = '*']) =>
      FakeListTransformBuilder(_listValue);

  @override
  PostgrestTransformBuilder<Map<String, dynamic>?> maybeSingle() =>
      FakeMaybeSingleTransformBuilder(_singleValue);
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

void main() {
  setUpAll(() {
    registerFallbackValue(<String, dynamic>{});
  });

  testWidgets('Validar todas executa UPDATE com status validado em atividades',
      (tester) async {
    final mockSupabase = MockSupabaseClient();
    final mockAuth = MockGoTrueClient();
    final mockUser = MockUser();
    final mockVwUsuarios = MockSupabaseQueryBuilder();
    final mockAtividades = MockSupabaseQueryBuilder();

    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(mockUser);
    when(() => mockUser.id).thenReturn('sup-123');

    when(() => mockSupabase.from('vw_usuarios_publico'))
        .thenAnswer((_) => mockVwUsuarios);
    when(() => mockVwUsuarios.select('nome')).thenAnswer(
      (_) => FakeFilterBuilder(singleValue: {'nome': 'Maria Eduarda'}),
    );

    when(() => mockSupabase.from('atividades'))
        .thenAnswer((_) => mockAtividades);
    when(() => mockAtividades.select(any())).thenAnswer(
      (_) => FakeFilterBuilder(
        listValue: [
          {
            'id': 'ativ-1',
            'tipo': 'padrao',
            'status': 'pendente_validacao',
            'data_registro': '2026-12-20',
            'lista_atividades_padrao': {'nome': 'Verificação de sinais vitais'},
          },
        ],
      ),
    );
    when(() => mockAtividades.update(any())).thenAnswer(
      (_) => FakeFilterBuilder(
        listValue: [
          {'id': 'ativ-1'},
        ],
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: ValidarAtividadeDetalheScreen(alunoId: 'aluno-1'),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('Aluno: Maria Eduarda'), findsOneWidget);
    expect(find.text('Verificação de sinais vitais'), findsOneWidget);
    expect(find.text('Data: 20/12/2026'), findsOneWidget);

    await tester.tap(find.text('VALIDAR TODAS'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Validar'));
    await tester.pumpAndSettle();

    final captured = verify(() => mockAtividades.update(captureAny()))
        .captured
        .single as Map<dynamic, dynamic>;
    expect(captured['status'], 'validado');
    expect(captured['validado_por'], 'sup-123');
    expect(captured['updated_by'], 'sup-123');
    expect(captured['validado_em'], isNotNull);
  });
}
