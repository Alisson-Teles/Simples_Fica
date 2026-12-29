import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:git/data/api_client.dart';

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

    // Test 07: Ensures HTTP error responses are preserved.
    test('Preserves HTTP error responses', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      final response = await apiClient.get('/api/categorias');

      expect(response.statusCode, 500);
      expect(response.body, 'Internal Server Error');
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
        throwsA(isA<StateError>()),
      );
    });
    // Test 09: Validates the request timeout.
    test('Throws a TimeoutException when the request takes too long', () async {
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
          throwsA(isA<TimeoutException>()),
        );
      } finally {
        // Completes the simulated pending request.
        pendingResponse.complete(http.Response('[]', 200));
      }
    });
    // Test 10: Validates HTTP connection failures.
    test('Propagates connection failures', () async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Connection failed', request.url);
      });

      final apiClient = ApiClient(client: mockClient, baseUrl: baseUrl);

      addTearDown(apiClient.close);

      await expectLater(
        apiClient.get('/api/categorias'),
        throwsA(isA<http.ClientException>()),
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
        throwsA(isA<ArgumentError>()),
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
        throwsA(isA<ArgumentError>()),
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
        throwsA(isA<StateError>()),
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
  });
}
