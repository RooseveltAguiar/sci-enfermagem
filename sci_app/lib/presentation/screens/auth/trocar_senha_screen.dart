import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../providers/auth_provider.dart';
import '../../widgets/logout_button.dart';

class TrocarSenhaScreen extends ConsumerStatefulWidget {
  const TrocarSenhaScreen({super.key});

  @override
  ConsumerState<TrocarSenhaScreen> createState() => _TrocarSenhaScreenState();
}

class _TrocarSenhaScreenState extends ConsumerState<TrocarSenhaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _novaSenhaController = TextEditingController();
  final _confirmarSenhaController = TextEditingController();

  bool _ocultarNova = true;
  bool _ocultarConfirmar = true;
  bool _salvando = false;

  @override
  void dispose() {
    _novaSenhaController.dispose();
    _confirmarSenhaController.dispose();
    super.dispose();
  }

  Future<void> _salvarNovaSenha() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);
    try {
      final supabase = ref.read(supabaseClientProvider);
      await supabase.auth.updateUser(
        UserAttributes(
          password: _novaSenhaController.text,
          data: const {'trocar_senha': false},
        ),
      );

      ref.invalidate(userProfileProvider);
      final perfil = await ref.read(userProfileProvider.future);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Senha alterada com sucesso!'),
          backgroundColor: Color(0xFF1B6B45),
        ),
      );

      switch (perfil) {
        case 'supervisor':
          context.go('/supervisor/home');
          break;
        case 'professor':
          context.go('/professor/home');
          break;
        case 'coordenacao':
          context.go('/coordenacao/home');
          break;
        case 'aluno':
        default:
          context.go('/aluno/home');
          break;
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erro ao alterar senha: $msg'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Definir Nova Senha'),
          automaticallyImplyLeading: false,
          actions: [
            IconButton(
              icon: const Icon(Icons.logout_rounded),
              tooltip: 'Sair',
              onPressed: () => LogoutButton.confirmarLogout(context, ref),
            ),
          ],
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(
                      Icons.lock_reset_rounded,
                      size: 56,
                      color: Color(0xFF1B6B45),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Primeiro acesso detectado',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Por segurança, defina uma nova senha pessoal (mínimo de 8 caracteres) para continuar usando o sistema.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.black54),
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: _novaSenhaController,
                      obscureText: _ocultarNova,
                      enabled: !_salvando,
                      decoration: InputDecoration(
                        labelText: 'Nova senha',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _ocultarNova ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _ocultarNova = !_ocultarNova),
                        ),
                      ),
                      validator: (val) {
                        if (val == null || val.length < 8) {
                          return 'A senha deve ter pelo menos 8 caracteres.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _confirmarSenhaController,
                      obscureText: _ocultarConfirmar,
                      enabled: !_salvando,
                      decoration: InputDecoration(
                        labelText: 'Confirmar nova senha',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(
                            _ocultarConfirmar
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(() => _ocultarConfirmar = !_ocultarConfirmar),
                        ),
                      ),
                      validator: (val) {
                        if (val != _novaSenhaController.text) {
                          return 'As senhas não coincidem.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: const Color(0xFF1B6B45),
                      ),
                      onPressed: _salvando ? null : _salvarNovaSenha,
                      child: _salvando
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('SALVAR NOVA SENHA'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
