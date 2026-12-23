import 'package:flutter_test/flutter_test.dart';
import 'package:sci_app/router/app_router.dart';

void main() {
  group('resolveAppRedirect — troca de senha obrigatória no 1º login', () {
    test('força /trocar-senha para usuário autenticado com trocar_senha=true em qualquer rota', () {
      for (final rota in [
        '/login',
        '/aluno/home',
        '/supervisor/home',
        '/professor/home',
        '/coordenacao/home',
        '/coordenacao/configuracoes',
      ]) {
        final target = resolveAppRedirect(
          isAuth: true,
          isAuthLoading: false,
          precisaTrocarSenha: true,
          matchedLocation: rota,
          isProfileLoading: false,
          perfil: 'aluno',
          termoPendente: false,
        );
        expect(target, equals('/trocar-senha'), reason: 'rota=$rota');
      }
    });

    test('não entra em loop quando já está em /trocar-senha com trocar_senha=true', () {
      final target = resolveAppRedirect(
        isAuth: true,
        isAuthLoading: false,
        precisaTrocarSenha: true,
        matchedLocation: '/trocar-senha',
        isProfileLoading: false,
        perfil: 'professor',
        termoPendente: false,
      );
      expect(target, isNull);
    });

    test('redireciona de /trocar-senha para home do perfil após trocar senha', () {
      final target = resolveAppRedirect(
        isAuth: true,
        isAuthLoading: false,
        precisaTrocarSenha: false,
        matchedLocation: '/trocar-senha',
        isProfileLoading: false,
        perfil: 'professor',
        termoPendente: false,
      );
      expect(target, equals('/professor/home'));
    });

    test('não afeta usuários existentes sem a marca trocar_senha', () {
      final target = resolveAppRedirect(
        isAuth: true,
        isAuthLoading: false,
        precisaTrocarSenha: false,
        matchedLocation: '/coordenacao/home',
        isProfileLoading: false,
        perfil: 'coordenacao',
        termoPendente: false,
      );
      expect(target, isNull);
    });

    test('usuário não autenticado em /trocar-senha volta para /login', () {
      final target = resolveAppRedirect(
        isAuth: false,
        isAuthLoading: false,
        precisaTrocarSenha: true,
        matchedLocation: '/trocar-senha',
        isProfileLoading: false,
        perfil: null,
        termoPendente: false,
      );
      expect(target, equals('/login'));
    });
  });
}
