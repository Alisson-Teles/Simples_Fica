import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../models/auth_models.dart';

typedef TokenProvider = String? Function();
typedef UnauthorizedCallback = FutureOr<void> Function(String message);

// Centralizes HTTP communication with the API.
class ApiClient {
  static const String _defaultBaseUrl = String.fromEnvironment('API_BASE_URL');

  static const Duration _defaultTimeout = Duration(seconds: 10);

  final String _baseUrl;
  final http.Client _client;

  final Duration timeout;
  final TokenProvider? tokenProvider;
  final int Function()? sessionVersion;
  final bool Function()? allowAuthentication;
  final UnauthorizedCallback? onUnauthorized;

  // Allows dependency injection and custom configuration.
  ApiClient({
    String? baseUrl,
    http.Client? client,
    this.timeout = _defaultTimeout,
    this.tokenProvider,
    this.sessionVersion,
    this.allowAuthentication,
    this.onUnauthorized,
  }) : _baseUrl = baseUrl ?? _defaultBaseUrl,
       _client = client ?? http.Client();

  // Builds and validates the complete endpoint URL.
  Uri _buildUri(String endpoint) {
    final trimmedBaseUrl = _baseUrl.trim();

    if (trimmedBaseUrl.isEmpty) {
      throw StateError('API_BASE_URL não foi configurada.');
    }

    final baseUri = Uri.parse(trimmedBaseUrl);

    // Validates the protocol, host and user information.
    if ((baseUri.scheme != 'https' && baseUri.scheme != 'http') ||
        baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment) {
      throw StateError('Endereço base da API inválido.');
    }

    // Requires HTTPS in production builds.
    if (kReleaseMode && baseUri.scheme != 'https') {
      throw StateError('A API deve utilizar HTTPS em produção.');
    }

    final endpointUri = Uri.parse(endpoint);

    // Rejects absolute URLs and external authorities.
    if (endpointUri.hasScheme ||
        endpointUri.hasAuthority ||
        endpointUri.hasFragment ||
        endpoint.contains('\\')) {
      throw ArgumentError('O endpoint deve ser um caminho relativo à API.');
    }

    final requestUri = baseUri.resolveUri(endpointUri);

    // Ensures the request remains within the configured origin.
    if (requestUri.scheme != baseUri.scheme ||
        requestUri.host != baseUri.host ||
        requestUri.port != baseUri.port) {
      throw ArgumentError('Destino da requisição não autorizado.');
    }

    return requestUri;
  }

  // Builds the HTTP headers and adds authentication when required.
  Map<String, String> _buildHeaders({
    required bool authenticated,
    String? tokenOverride,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };

    if (authenticated) {
      // Even an explicit token must not turn a demo into an API session.
      if (allowAuthentication?.call() == false) {
        throw const ApiException(
          statusCode: 403,
          message: 'Autenticação indisponível neste modo.',
        );
      }
      final token = tokenOverride ?? tokenProvider?.call();

      if (token == null || token.trim().isEmpty) {
        throw const ApiException(
          statusCode: 401,
          message: 'Autenticação necessária.',
        );
      }

      headers['Authorization'] = 'Bearer ${token.trim()}';
    }

    return headers;
  }

  // Executes HTTP requests using a single communication flow.
  Future<http.Response> _sendRequest(
    String method,
    String endpoint, {
    Object? body,
    bool authenticated = false,
    String? tokenOverride,
  }) async {
    try {
      final version = sessionVersion?.call();
      final uri = _buildUri(endpoint);

      final request = http.Request(method, uri);

      // Prevents automatic redirects to unintended destinations.
      request.followRedirects = false;

      request.headers.addAll(
        _buildHeaders(
          authenticated: authenticated,
          tokenOverride: tokenOverride,
        ),
      );

      if (method == 'POST' || method == 'PUT') {
        request.body = jsonEncode(body);
      }

      final response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);

      // A delayed 401 must never invalidate a newer session.
      if (authenticated && version != sessionVersion?.call()) {
        throw const ApiException(
          message: 'A sessão mudou durante a requisição.',
        );
      }
      await _validateResponse(
        response,
        authenticated:
            authenticated &&
            (sessionVersion == null ||
                tokenOverride == null ||
                tokenOverride == tokenProvider?.call()),
      );

      return response;
    } on TimeoutException {
      throw const ApiException(
        message: 'Tempo limite esgotado ao conectar com a API.',
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Não foi possível conectar ao servidor.',
      );
    } on StateError catch (error) {
      throw ApiException(message: error.message.toString());
    } on ArgumentError {
      throw const ApiException(
        message: 'Destino da requisição não autorizado.',
      );
    } on FormatException {
      throw const ApiException(
        message: 'Formato de dados ou endereço da API inválido.',
      );
    }
  }

  // Retrieves information from the API.
  Future<http.Response> get(
    String endpoint, {
    bool authenticated = false,
    String? tokenOverride,
  }) {
    return _sendRequest(
      'GET',
      endpoint,
      authenticated: authenticated,
      tokenOverride: tokenOverride,
    );
  }

  // Sends information to the API.
  Future<http.Response> post(
    String endpoint, {
    Object? body,
    bool authenticated = false,
    String? tokenOverride,
  }) {
    return _sendRequest(
      'POST',
      endpoint,
      body: body,
      authenticated: authenticated,
      tokenOverride: tokenOverride,
    );
  }

  // Updates existing information.
  Future<http.Response> put(
    String endpoint, {
    Object? body,
    bool authenticated = false,
    String? tokenOverride,
  }) {
    return _sendRequest(
      'PUT',
      endpoint,
      body: body,
      authenticated: authenticated,
      tokenOverride: tokenOverride,
    );
  }

  // Requests the deletion of a resource.
  Future<http.Response> delete(
    String endpoint, {
    bool authenticated = false,
    String? tokenOverride,
  }) {
    return _sendRequest(
      'DELETE',
      endpoint,
      authenticated: authenticated,
      tokenOverride: tokenOverride,
    );
  }

  // Validates HTTP responses and handles authentication failures.
  Future<void> _validateResponse(
    http.Response response, {
    required bool authenticated,
  }) async {
    final statusCode = response.statusCode;

    if (statusCode >= 200 && statusCode < 300) {
      return;
    }

    final bodyText = utf8.decode(response.bodyBytes, allowMalformed: true);

    final message = _extractErrorMessage(statusCode, bodyText);

    // Notifies the session only when an authenticated request fails.
    if (statusCode == 401 && authenticated && onUnauthorized != null) {
      await onUnauthorized!(message);
    }

    throw ApiException(statusCode: statusCode, message: message);
  }

  // Extracts error messages returned by the API.
  String _extractErrorMessage(int statusCode, String bodyText) {
    if (bodyText.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(bodyText);

        if (decoded is Map<String, dynamic>) {
          final detail = decoded['detail'];

          if (detail is String && detail.trim().isNotEmpty) {
            return detail.trim();
          }

          final errors = decoded['errors'];

          if (errors is Map<String, dynamic>) {
            final messages = <String>[];

            for (final entry in errors.values) {
              if (entry is List) {
                for (final item in entry) {
                  if (item is String && item.trim().isNotEmpty) {
                    messages.add(item.trim());
                  }
                }
              }
            }

            if (messages.isNotEmpty) {
              return messages.join(' ');
            }
          }

          final message = decoded['message'];

          if (message is String && message.trim().isNotEmpty) {
            return message.trim();
          }

          final title = decoded['title'];

          if (title is String && title.trim().isNotEmpty) {
            return title.trim();
          }
        }
      } on FormatException {
        // Uses the default message when the body is not JSON.
      }
    }

    if (statusCode >= 300 && statusCode < 400) {
      return 'Redirecionamento HTTP não autorizado.';
    }

    switch (statusCode) {
      case 400:
        return 'Dados inválidos. Verifique os campos preenchidos.';
      case 401:
        return 'Sessão expirada ou credenciais inválidas.';
      case 403:
        return 'Você não tem permissão para realizar esta ação.';
      case 404:
        return 'Recurso não encontrado.';
      case 409:
        return 'Registro já cadastrado.';
      case 429:
        return 'Muitas tentativas. Aguarde alguns instantes e tente novamente.';
      default:
        return 'Erro inesperado na API (HTTP $statusCode).';
    }
  }

  // Releases the resources used by the HTTP client.
  void close() {
    _client.close();
  }
}
