
import 'package:flutter/material.dart';

import '../../state/app_scope.dart';
import '../../theme/app_theme.dart';
import '../auth/login_view.dart';
import 'main_navigation_view.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() =>
      _SplashViewState();
}

class _SplashViewState extends State<SplashView> {
  bool _iniciado = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_iniciado) return;
    _iniciado = true;
    _inicializar();
  }

  Future<void> _inicializar() async {
    final sessao = AppScope.of(context);
    final delay = Future<void>.delayed(const Duration(seconds: 2));
    final restauradaFuture = sessao.restaurarSessao();

    await delay;
    final sessaoRestaurada = await restauradaFuture;

    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => sessaoRestaurada
            ? const MainNavigationView()
            : const LoginView(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppTheme.brown,

      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(32),

            child: Text(
              'O que fica perto,\nfica fácil.',
              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1.2,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
