
import 'package:flutter/material.dart';

import '../../models/auth_models.dart';
import '../../models/conta_demo.dart';
import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/app_feedback.dart';

import '../admin/admin_demo_view.dart';
import '../auth/login_view.dart';
import '../info/help_view.dart';
import '../info/how_it_works_view.dart';
import '../info/settings_view.dart';
import '../merchant/merchant_dashboard_view.dart';

import 'edit_profile_view.dart';

class ProfileView extends StatelessWidget {
  final VoidCallback onFavoritosPressed;

  const ProfileView({
    super.key,
    required this.onFavoritosPressed,
  });

  void _abrir(
      BuildContext context,
      Widget pagina,
      ) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => pagina,
      ),
    );
  }

  Future<void> _editarPerfil(
      BuildContext context,
      ) async {
    final sessao = AppScope.of(context);

    final salvo = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => EditProfileView(
          perfil: sessao.perfil,
        ),
      ),
    );

    if (!context.mounted) return;

    if (salvo == true) {
      mostrarAviso(
        context,
        'Perfil demonstrativo atualizado.',
      );
    }
  }

  Future<void> _atualizarSessao(BuildContext context) async {
    final sessao = AppScope.of(context);
    try {
      await sessao.atualizarUsuarioAutenticado();
      if (!context.mounted) return;
      mostrarAviso(context, 'Sessão validada com sucesso.');
    } on ApiException catch (e) {
      if (!context.mounted) return;
      mostrarAviso(context, e.message);
      if (e.isUnauthorized || e.isForbidden) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(
            builder: (_) => const LoginView(),
          ),
          (route) => false,
        );
      }
    }
  }

  Future<void> _sair(BuildContext context) async {
    final sessao = AppScope.of(context);

    if (sessao.confirmarAoSair) {
      final confirmou = await confirmarAcao(
        context,
        titulo: sessao.ehAutenticado
            ? 'Sair da sua conta?'
            : 'Sair da conta de teste?',
        mensagem: sessao.ehAutenticado
            ? 'O token de sessão será removido deste dispositivo. '
                'Deseja voltar ao login?'
            : 'Seus favoritos e negócios '
                'demonstrativos serão preservados '
                'enquanto o aplicativo estiver aberto. '
                'Deseja voltar ao login?',
        confirmar: 'Sair',
      );

      if (!context.mounted || !confirmou) return;
    }

    await AppScope.of(context).encerrarSessao();

    if (!context.mounted) return;

    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const LoginView(),
      ),
          (route) => false,
    );
  }

  Widget _opcao(
      IconData icone,
      String titulo,
      VoidCallback onTap,
      ) {
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.only(bottom: 10),
      child: ListTile(
        leading: Icon(
          icone,
          color: AppTheme.primary,
        ),
        title: Text(titulo),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sessao = AppScope.of(context);

    final perfil = sessao.perfil;
    final tipo = sessao.tipoAcesso;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Meu perfil'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 30,
                      backgroundColor:
                      Color(0xFFF4E3D7),
                      child: Icon(
                        Icons.person_outline,
                        color: AppTheme.primary,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text(
                            perfil.nome,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.brown,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            perfil.email,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Chip(
                            label: Text(
                              sessao.ehAutenticado
                                  ? tipo.titulo
                                  : (sessao.ehVisitante
                                      ? 'Visitante'
                                      : '${tipo.titulo} (demo)'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Dica controlada pelas Configurações.
            if (sessao.mostrarDicas) ...[
              const SizedBox(height: 12),
              const Card(
                color: Color(0xFFFFF3DC),
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.tips_and_updates_outlined,
                        color: AppTheme.primary,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Dica: você pode trocar de '
                              'conta sem perder os favoritos '
                              'da conta anterior nesta execução.',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 20),

            if (sessao.podeEditarPerfil)
              _opcao(
                Icons.person_outline,
                'Dados pessoais',
                    () => _editarPerfil(context),
              ),

            if (sessao.ehAutenticado)
              _opcao(
                Icons.verified_user_outlined,
                'Validar sessão na API',
                    () => _atualizarSessao(context),
              ),

            _opcao(
              Icons.favorite_border,
              'Meus favoritos',
              onFavoritosPressed,
            ),

            if (sessao.podeAcessarAreaComerciante)
              _opcao(
                Icons.storefront_outlined,
                sessao.ehAutenticado
                    ? 'Meus negócios'
                    : 'Meus negócios (demo)',
                    () => _abrir(
                  context,
                  const MerchantDashboardView(),
                ),
              ),

            if (sessao.podeAcessarAreaAdmin)
              _opcao(
                Icons.admin_panel_settings_outlined,
                sessao.ehAutenticado
                    ? 'Painel administrativo'
                    : 'Painel administrativo (demo)',
                    () => _abrir(
                  context,
                  const AdminDemoView(),
                ),
              ),

            // ETAPA 7
            _opcao(
              Icons.lightbulb_outline,
              'Como funciona',
                  () => _abrir(
                context,
                const HowItWorksView(),
              ),
            ),

            _opcao(
              Icons.help_outline,
              'Central de ajuda',
                  () => _abrir(
                context,
                const HelpView(),
              ),
            ),

            _opcao(
              Icons.settings_outlined,
              'Configurações',
                  () => _abrir(
                context,
                const SettingsView(),
              ),
            ),

            _opcao(
              Icons.switch_account_outlined,
              sessao.ehVisitante
                  ? 'Entrar ou criar conta'
                  : 'Trocar conta',
                  () => _abrir(
                context,
                const LoginView(),
              ),
            ),

            if (!sessao.ehVisitante)
              _opcao(
                Icons.logout,
                sessao.ehAutenticado
                    ? 'Sair da conta'
                    : 'Sair da demonstração',
                    () => _sair(context),
              ),

            const SizedBox(height: 16),

            Text(
              sessao.ehAutenticado
                  ? 'Sessão autenticada via API com token seguro '
                      'e permissões aplicadas ao perfil ${tipo.titulo}.'
                  : 'Os acessos demonstrativos são fictícios. '
                      'Entre com uma conta cadastrada na API '
                      'para usar autenticação real.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF78645C),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
