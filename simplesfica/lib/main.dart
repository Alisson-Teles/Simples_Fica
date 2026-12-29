import 'dart:async';

import 'package:flutter/material.dart';

import 'theme/app_theme.dart';
import 'state/app_session.dart';
import 'state/app_scope.dart';

import 'views/core/splash_view.dart';
import 'views/info/not_found_view.dart';

void main() {
  runApp(const SimplesFicaApp());
}

class SimplesFicaApp extends StatefulWidget {
  const SimplesFicaApp({super.key});

  @override
  State<SimplesFicaApp> createState() => _SimplesFicaAppState();
}

class _SimplesFicaAppState extends State<SimplesFicaApp>
    with WidgetsBindingObserver {
  final AppSession _sessao = AppSession();

  @override
  void initState() {
    super.initState();

    // Registers the application lifecycle observer.
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Revalidates the session when the app returns to the foreground.
    if (state == AppLifecycleState.resumed) {
      unawaited(_sessao.validateSessionExpiration());
    }
  }

  @override
  void dispose() {
    // Removes the application lifecycle observer.
    WidgetsBinding.instance.removeObserver(this);

    _sessao.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      notifier: _sessao,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Simples Fica',
        theme: AppTheme.lightTheme,
        home: const SplashView(),

        // ETAPA 7: destino não reconhecido.
        onUnknownRoute: (settings) {
          return MaterialPageRoute<void>(
            settings: settings,
            builder: (_) => const NotFoundView(),
          );
        },
      ),
    );
  }
}
