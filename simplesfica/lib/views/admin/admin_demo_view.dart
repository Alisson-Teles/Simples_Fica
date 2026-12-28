
import 'package:flutter/material.dart';

import '../../models/conta_demo.dart';
import '../../state/app_scope.dart';
import '../../widgets/auth/auth_guard.dart';

import 'admin_dashboard_view.dart';

class AdminDemoView extends StatelessWidget {
  const AdminDemoView({super.key});

  @override
  Widget build(BuildContext context) {
    final sessao = AppScope.of(context);

    return AuthGuard(
      perfisPermitidos: const {TipoAcessoDemo.administrador},
      titulo: 'Administração',
      mensagemNegado:
          'Apenas contas com perfil Administrador podem abrir este painel.',
      child: AdminDashboardView(
        estado: sessao.administracao,
      ),
    );
  }
}
