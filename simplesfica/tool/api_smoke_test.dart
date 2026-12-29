import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:git/data/categorias_api.dart';
import 'package:git/data/token_storage.dart';
import 'package:git/models/auth_models.dart';
import 'package:git/state/app_session.dart';

// Explicit opt-in only. Never use real customer credentials in this test.
void main() {
  test('Homologação: login, categorias, identificação, restauração e saída', () async {
    final env = Platform.environment;
    final url = Uri.tryParse(env['SF_API_URL'] ?? '');
    final email = env['SF_TEST_EMAIL'] ?? '';
    final password = env['SF_TEST_PASSWORD'] ?? '';
    if (url == null ||
        url.host.isEmpty ||
        url.userInfo.isNotEmpty ||
        url.hasFragment ||
        url.hasQuery ||
        (url.path != '' && url.path != '/') ||
        (url.scheme != 'https' &&
            !(url.scheme == 'http' &&
                ['127.0.0.1', '::1'].contains(url.host))) ||
        email.trim().isEmpty ||
        password.isEmpty) {
      fail(
        'Configure SF_API_URL (HTTPS ou HTTP em loopback), SF_TEST_EMAIL e SF_TEST_PASSWORD.',
      );
    }
    final storage = InMemoryTokenStorage();
    AppSession open() =>
        AppSession(baseUrl: url.toString(), tokenStorage: storage);
    var session = open();
    var step = 'login';
    try {
      await session.login(email, password);
      expect(session.ehAutenticado, isTrue);
      final id = session.usuarioApi!.id;
      step = 'categorias públicas';
      await buscarCategorias(session.apiClient);
      step = 'identificação';
      await session.atualizarUsuarioAutenticado();
      expect(session.usuarioApi?.id == id, isTrue);
      step = 'restauração';
      final previous = session;
      session = open();
      previous.dispose();
      expect(await session.restaurarSessao(), isTrue);
      expect(session.usuarioApi?.id == id, isTrue);
      step = 'saída';
      await session.encerrarSessao();
      expect(session.ehVisitante, isTrue);
      expect(await storage.readToken() == null, isTrue);
    } on ApiException catch (e) {
      fail(
        'Falha em $step (HTTP ${e.statusCode ?? "indisponível"}). Verifique o contrato da API.',
      );
    } finally {
      session.dispose();
      await storage.clear();
    }
  });
}
