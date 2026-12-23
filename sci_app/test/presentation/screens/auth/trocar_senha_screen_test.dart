import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sci_app/presentation/screens/auth/trocar_senha_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

class FakeUserAttributes extends Fake implements UserAttributes {}

void main() {
  late MockSupabaseClient mockSupabase;
  late MockGoTrueClient mockAuth;

  setUpAll(() {
    registerFallbackValue(FakeUserAttributes());
  });

  setUp(() {
    mockSupabase = MockSupabaseClient();
    mockAuth = MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
  });

  Widget buildScreen() {
    return ProviderScope(
      overrides: [
        supabaseClientProvider.overrideWithValue(mockSupabase),
      ],
      child: const MaterialApp(
        home: TrocarSenhaScreen(),
      ),
    );
  }

  testWidgets('valida tamanho mínimo de 8 caracteres', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.enterText(find.byType(TextFormField).at(0), '1234567');
    await tester.enterText(find.byType(TextFormField).at(1), '1234567');
    await tester.tap(find.text('SALVAR NOVA SENHA'));
    await tester.pump();

    expect(find.text('A senha deve ter pelo menos 8 caracteres.'), findsOneWidget);
    verifyNever(() => mockAuth.updateUser(any()));
  });

  testWidgets('valida confirmação igual à nova senha', (tester) async {
    await tester.pumpWidget(buildScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'SenhaForte123');
    await tester.enterText(find.byType(TextFormField).at(1), 'OutraSenha123');
    await tester.tap(find.text('SALVAR NOVA SENHA'));
    await tester.pump();

    expect(find.text('As senhas não coincidem.'), findsOneWidget);
    verifyNever(() => mockAuth.updateUser(any()));
  });

  testWidgets('mostra erro da API sem exibir sucesso falso', (tester) async {
    when(() => mockAuth.updateUser(any()))
        .thenThrow(const AuthException('Falha ao atualizar credenciais'));

    await tester.pumpWidget(buildScreen());
    await tester.enterText(find.byType(TextFormField).at(0), 'SenhaForte123');
    await tester.enterText(find.byType(TextFormField).at(1), 'SenhaForte123');
    await tester.tap(find.text('SALVAR NOVA SENHA'));
    await tester.pumpAndSettle();

    expect(find.text('Senha alterada com sucesso!'), findsNothing);
    expect(find.textContaining('Erro ao alterar senha:'), findsOneWidget);
  });
}
