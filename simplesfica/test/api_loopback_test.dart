import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:git/data/categorias_api.dart';
import 'package:git/data/token_storage.dart';
import 'package:git/models/auth_models.dart';
import 'package:git/state/app_session.dart';

// Exercise the real HTTP transport without sending credentials off this host.
void main() {
  test(
    'HTTP loopback: categories, login, restore, forbidden and revoked session',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() async {
        await server.close(force: true);
      });
      final baseUrl = 'http://127.0.0.1:${server.port}';
      final storage = InMemoryTokenStorage();
      final user = {
        'id': 42,
        'nome': 'Teste',
        'email': 'a@example.org',
        'tipo': 'Cliente',
        'status': 'Ativo',
      };
      final requests = <String>[];
      server.listen((req) async {
        final auth = req.headers.value(HttpHeaders.authorizationHeader);
        final body = await utf8.decoder.bind(req).join();
        final path = req.uri.path;
        requests.add('${req.method} $path');
        final res = req.response;
        res.headers.contentType = ContentType.json;
        if (path == '/api/categorias' && auth == null) {
          res.write(
            jsonEncode([
              {'id': 1, 'nome': 'Saúde'},
            ]),
          );
        } else if (path == '/api/auth/login' &&
            auth == null &&
            jsonDecode(body)['email'] == 'a@example.org') {
          res.write(
            jsonEncode({
              'token': 'test-only',
              'usuario': user,
              'expiraEm': DateTime.now()
                  .toUtc()
                  .add(const Duration(hours: 1))
                  .toIso8601String(),
            }),
          );
        } else if (path == '/api/auth/me' && auth == 'Bearer test-only') {
          res.write(jsonEncode(user));
        } else if (path == '/forbidden' && auth == 'Bearer test-only') {
          res.statusCode = 403;
        } else {
          res.statusCode = 401;
        }
        await res.close();
      });
      final first = AppSession(baseUrl: baseUrl, tokenStorage: storage);
      try {
        await first.login('A@example.org', 'test');
        expect((await buscarCategorias(first.apiClient)).single.nome, 'Saúde');
      } finally {
        first.dispose();
      }
      final next = AppSession(baseUrl: baseUrl, tokenStorage: storage);
      addTearDown(next.dispose);
      expect(await next.restaurarSessao(), isTrue);
      await expectLater(
        next.apiClient.get('/forbidden', authenticated: true),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 403)),
      );
      expect(next.ehAutenticado, isTrue);
      await expectLater(
        next.apiClient.get('/revoked', authenticated: true),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
      expect(next.ehVisitante, isTrue);
      expect(await storage.readToken(), isNull);
      expect(requests, [
        'POST /api/auth/login',
        'GET /api/categorias',
        'GET /api/auth/me',
        'GET /forbidden',
        'GET /revoked',
      ]);
    },
  );
}
