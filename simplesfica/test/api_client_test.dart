import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:git/data/api_client.dart';
import 'package:git/models/auth_models.dart';

void main() {
  const baseUrl = 'https://api.example.com/';

  group('ApiClient', () {
    // Test 01: Validates the GET method.
    test('GET returns the expected response', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');

        return http.Response('[{"id":1,"nome":"Tecnologia"}]', 200);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.get('/api/categorias');

      expect(response.statusCode, 200);
      expect(jsonDecode(response.body), [
        {'id': 1, 'nome': 'Tecnologia'},
      ]);
    });

    // Test 02: Validates the complete endpoint URL.
    test('Builds the correct endpoint URL', () async {
      final mockClient = MockClient((request) async {
        expect(
          request.url.toString(),
          'https://api.example.com/api/categorias',
        );

        return http.Response('[]', 200);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await apiClient.get('/api/categorias');
    });

    // Test 03: Validates the default HTTP headers.
    test('Includes the expected JSON headers', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers['accept'], 'application/json');

        expect(request.headers['content-type'], contains('application/json'));

        return http.Response('[]', 200);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await apiClient.get('/api/categorias');
    });

    // Test 04: Validates POST requests and JSON encoding.
    test('POST sends the expected JSON body', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');

        expect(jsonDecode(request.body), {'nome': 'Tecnologia'});

        return http.Response('{}', 201);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.post(
        '/api/categorias',
        body: {'nome': 'Tecnologia'},
      );

      expect(response.statusCode, 201);
    });

    // Test 05: Validates PUT requests and JSON encoding.
    test('PUT sends the expected JSON body', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'PUT');

        expect(jsonDecode(request.body), {'nome': 'Eletronicos'});

        return http.Response('{}', 200);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.put(
        '/api/categorias/1',
        body: {'nome': 'Eletronicos'},
      );

      expect(response.statusCode, 200);
    });

    // Test 06: Validates DELETE requests.
    test('DELETE uses the correct HTTP method', () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'DELETE');

        expect(request.url.path, '/api/categorias/1');

        return http.Response('', 204);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.delete('/api/categorias/1');

      expect(response.statusCode, 204);
    });

    // Test 07: Ensures HTTP errors are converted into ApiException.
    test('Throws an ApiException for HTTP error responses', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 500)
              .having(
                (error) => error.message,
                'message',
                'Erro inesperado na API (HTTP 500).',
              ),
        ),
      );
    });

    // Test 08: Validates missing base URL configuration.
    test('Throws an error when base URL is empty', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: '');

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'API_BASE_URL não foi configurada.',
          ),
        ),
      );
    });

    // Test 09: Validates the request timeout.
    test('Throws an ApiException when the request times out', () async {
      final pendingResponse = Completer<http.Response>();

      final mockClient = MockClient((request) {
        return pendingResponse.future;
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        timeout: const Duration(milliseconds: 100),
      );

      addTearDown(apiClient.close);

      try {
        await expectLater(
          apiClient.get('/api/categorias'),
          throwsA(
            isA<ApiException>().having(
              (error) => error.message,
              'message',
              'Tempo limite esgotado ao conectar com a API.',
            ),
          ),
        );
      } finally {
        // Completes the simulated pending request.
        pendingResponse.complete(http.Response('[]', 200));
      }
    });

    // Test 10: Validates HTTP connection failures.
    test('Handles connection failures', () async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Connection failed', request.url);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Não foi possível conectar ao servidor.',
          ),
        ),
      );
    });

    // Test 11: Rejects absolute endpoint URLs.
    test('Rejects absolute endpoint URLs', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('https://external.example.com/data'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Destino da requisição não autorizado.',
          ),
        ),
      );
    });

    // Test 12: Rejects endpoints with an external authority.
    test('Rejects endpoints with an external authority', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('//external.example.com/data'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Destino da requisição não autorizado.',
          ),
        ),
      );
    });

    // Test 13: Rejects unsupported base URL protocols.
    test('Rejects unsupported base URL protocols', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: 'ftp://api.example.com/',
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Endereço base da API inválido.',
          ),
        ),
      );
    });

    // Test 14: Preserves valid query parameters.
    test('Preserves valid query parameters', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.host, 'api.example.com');
        expect(request.url.path, '/api/negocios');
        expect(request.url.queryParameters['page'], '2');

        return http.Response('[]', 200);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.get('/api/negocios?page=2');

      expect(response.statusCode, 200);
    });

    // Test 15: Ensures public requests do not expose authentication tokens.
    test('Public requests do not include authorization headers', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers.containsKey('authorization'), isFalse);

        return http.Response('[]', 200);
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'test-token',
      );

      addTearDown(apiClient.close);

      final response = await apiClient.get('/api/categorias');

      expect(response.statusCode, 200);
    });

    // Test 16: Validates the Bearer token in authenticated requests.
    test('Authenticated requests include the Bearer token', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer test-token');

        return http.Response('{}', 200);
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'test-token',
      );

      addTearDown(apiClient.close);

      final response = await apiClient.get('/api/auth/me', authenticated: true);

      expect(response.statusCode, 200);
    });

    // Test 17: Rejects authenticated requests without a valid token.
    test('Rejects authenticated requests without a token', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => null,
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/auth/me', authenticated: true),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 401)
              .having(
                (error) => error.message,
                'message',
                'Autenticação necessária.',
              ),
        ),
      );
    });

    // Test 18: Ensures the explicit token overrides the session token.
    test('Token override takes precedence over the session token', () async {
      final mockClient = MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer override-token');

        return http.Response('{}', 200);
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'session-token',
      );

      addTearDown(apiClient.close);

      final response = await apiClient.get(
        '/api/auth/me',
        authenticated: true,
        tokenOverride: 'override-token',
      );

      expect(response.statusCode, 200);
    });

    // Test 19: Notifies the session when an authenticated request returns 401.
    test('Authenticated HTTP 401 triggers the unauthorized callback', () async {
      var callbackCount = 0;
      String? callbackMessage;

      final mockClient = MockClient((request) async {
        return http.Response('', 401);
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'expired-token',
        onUnauthorized: (message) {
          callbackCount++;
          callbackMessage = message;
        },
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/auth/me', authenticated: true),
        throwsA(
          isA<ApiException>().having(
            (error) => error.statusCode,
            'statusCode',
            401,
          ),
        ),
      );

      expect(callbackCount, 1);
      expect(callbackMessage, 'Sessão expirada ou credenciais inválidas.');
    });

    // Test 20: Ensures public authentication failures do not invalidate sessions.
    test(
      'Public HTTP 401 does not trigger the unauthorized callback',
      () async {
        var callbackCount = 0;

        final mockClient = MockClient((request) async {
          return http.Response('', 401);
        });

        final apiClient = ApiClient(
          client: mockClient,
          baseUrl: baseUrl,
          tokenProvider: () => 'session-token',
          onUnauthorized: (message) {
            callbackCount++;
          },
        );

        addTearDown(apiClient.close);

        await expectLater(
          apiClient.post(
            '/api/auth/login',
            body: {'email': 'test@example.com', 'senha': 'invalid-password'},
          ),
          throwsA(
            isA<ApiException>().having(
              (error) => error.statusCode,
              'statusCode',
              401,
            ),
          ),
        );

        expect(callbackCount, 0);
      },
    );

    // Test 21: Ensures forbidden requests do not invalidate sessions.
    test('HTTP 403 does not trigger the unauthorized callback', () async {
      var callbackCount = 0;

      final mockClient = MockClient((request) async {
        return http.Response('', 403);
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'test-token',
        onUnauthorized: (message) {
          callbackCount++;
        },
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/protected-resource', authenticated: true),
        throwsA(
          isA<ApiException>()
              .having((error) => error.statusCode, 'statusCode', 403)
              .having(
                (error) => error.message,
                'message',
                'Você não tem permissão para realizar esta ação.',
              ),
        ),
      );

      expect(callbackCount, 0);
    });

    // Test 22: Ensures automatic HTTP redirects are disabled.
    test(
      'Rejects HTTP redirects and disables automatic redirect following',
      () async {
        final redirectClient = _RedirectTestClient();

        final apiClient = ApiClient(
          client: redirectClient,
          baseUrl: baseUrl,
          tokenProvider: () => 'test-token',
        );

        addTearDown(apiClient.close);

        await expectLater(
          apiClient.get('/api/auth/me', authenticated: true),
          throwsA(
            isA<ApiException>()
                .having((error) => error.statusCode, 'statusCode', 302)
                .having(
                  (error) => error.message,
                  'message',
                  'Redirecionamento HTTP não autorizado.',
                ),
          ),
        );

        expect(redirectClient.requestCount, 1);
        expect(redirectClient.followRedirects, isFalse);
      },
    );

    // Test 23: Rejects base URLs containing embedded credentials.
    test('Rejects base URLs containing credentials', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: 'https://user:password@api.example.com/',
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Endereço base da API inválido.',
          ),
        ),
      );
    });

    // Test 24: Prevents authentication tokens from reaching external URLs.
    test('Rejects authenticated requests to external URLs', () async {
      final mockClient = MockClient((request) async {
        fail('No HTTP request should be executed.');
      });

      final apiClient = ApiClient(
        client: mockClient,
        baseUrl: baseUrl,
        tokenProvider: () => 'sensitive-test-token',
      );

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('https://external.example.com/data', authenticated: true),
        throwsA(
          isA<ApiException>().having(
            (error) => error.message,
            'message',
            'Destino da requisição não autorizado.',
          ),
        ),
      );
    });
  });
}

// Simulates an HTTP redirect and captures the original request configuration.
class _RedirectTestClient extends http.BaseClient {
  int requestCount = 0;
  bool? followRedirects;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requestCount++;
    followRedirects = request.followRedirects;

    return http.StreamedResponse(
      Stream<List<int>>.value(<int>[]),
      302,
      headers: {'location': 'https://external.example.com/data'},
      request: request,
    );
  }
}
