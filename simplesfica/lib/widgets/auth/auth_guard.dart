import 'package:flutter/material.dart';

import '../../models/conta_demo.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../views/auth/login_view.dart';

class AuthGuard extends StatelessWidget {
  final Set<TipoAcessoDemo> perfisPermitidos;
  final bool exigirAutenticacaoReal;
  final String titulo;
  final String? mensagemNegado;
  final Widget child;
  final int? sessionVersion;

  const AuthGuard({
    super.key,
    required this.perfisPermitidos,
    required this.titulo,
    required this.child,
    this.exigirAutenticacaoReal = false,
    this.mensagemNegado,
    this.sessionVersion,
  });

  @override
  Widget build(BuildContext context) {
    final sessao = AppScope.of(context);
    final permitido = exigirAutenticacaoReal
        ? sessao.temPermissaoAutenticada(perfisPermitidos)
        : sessao.temPermissao(perfisPermitidos);

    if (permitido &&
        (sessionVersion == null || sessionVersion == sessao.sessionVersion)) {
      return child;
    }

    final aviso = permitido
        ? 'A sessão mudou. Abra esta tela novamente.'
        : sessao.ehVisitante
        ? 'Você precisa entrar com uma conta autorizada para acessar esta área.'
        : (exigirAutenticacaoReal && !sessao.ehAutenticado
              ? 'Esta área exige login autenticado na API.'
              : (mensagemNegado ??
                    'Seu perfil (${sessao.tipoAcesso.titulo}) não tem permissão para acessar esta área.'));

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(titulo)),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.lock_outline,
                    size: 56,
                    color: AppTheme.primary,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    sessao.ehVisitante
                        ? 'Acesso restrito'
                        : 'Permissão insuficiente',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.brown,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(aviso, textAlign: TextAlign.center),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginView()),
                          (route) => false,
                        );
                      },
                      icon: const Icon(Icons.login),
                      label: const Text('Ir para o login'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () {
                      Navigator.of(context).maybePop();
                    },
                    child: const Text('Voltar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// Capture the originating account before opening a route or dialog.
WidgetBuilder protectedBuilder(
  BuildContext context,
  Set<TipoAcessoDemo> roles,
  String title,
  WidgetBuilder builder,
) {
  final version = AppScope.of(context).sessionVersion;
  return (routeContext) => AuthGuard(
    sessionVersion: version,
    perfisPermitidos: roles,
    titulo: title,
    child: Builder(builder: builder),
  );
}
