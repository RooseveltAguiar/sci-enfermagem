import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sci_app/presentation/screens/supervisor/validar_lista_screen.dart';
import 'package:sci_app/providers/auth_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  testWidgets(
      'ValidarListaScreen exibe mensagem quando não há presenças pendentes',
      (tester) async {
    final mockSupabase = MockSupabaseClient();
    final mockAuth = MockGoTrueClient();
    when(() => mockSupabase.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(null);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          supabaseClientProvider.overrideWithValue(mockSupabase),
        ],
        child: const MaterialApp(
          home: ValidarListaScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    expect(
      find.text('Nenhuma presença pendente de validação.'),
      findsOneWidget,
    );
  });
}
