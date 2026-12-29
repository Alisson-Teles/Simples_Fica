import 'dart:convert';

import 'package:http/http.dart' as http;

// Centralizes HTTP communication with the API.
class ApiClient {
  // Retrieves the API address from the environment configuration.
  static const String _defaultBaseUrl = String.fromEnvironment('API_BASE_URL');

  final String _baseUrl;

  // Defines the default waiting time for each request.
  static const Duration _defaultTimeout = Duration(seconds: 10);

  // Stores the waiting time configured for this instance.
  final Duration _timeout;
  final http.Client _client;

  // Allows dependency injection and custom configuration.
  // Uses the default configuration when none is provided.
  ApiClient({http.Client? client, String? baseUrl, Duration? timeout})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? _defaultBaseUrl,
      _timeout = timeout ?? _defaultTimeout;
  // Builds the complete endpoint URL.
  // Builds and validates the complete endpoint URL.
  Uri _buildUri(String endpoint) {
    // Validates the base URL configuration.
    if (_baseUrl.isEmpty) {
      throw StateError('API_BASE_URL não foi configurada.');
    }

    final baseUri = Uri.parse(_baseUrl);

    // Validates the protocol, host and user information.
    if ((baseUri.scheme != 'https' && baseUri.scheme != 'http') ||
        baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty) {
      throw StateError('Endereço base da API inválido.');
    }

    final endpointUri = Uri.parse(endpoint);

    // Rejects absolute URLs and external authorities.
    if (endpointUri.hasScheme || endpointUri.hasAuthority) {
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

  // Defines the default HTTP headers.
  Map<String, String> _buildHeaders() {
    return {'Accept': 'application/json', 'Content-Type': 'application/json'};
  }

  // Retrieves information from the API.
  Future<http.Response> get(String endpoint) async {
    return await _client
        .get(_buildUri(endpoint), headers: _buildHeaders())
        .timeout(_timeout);
  }

  // Sends information to the API.
  Future<http.Response> post(String endpoint, {Object? body}) async {
    return await _client
        .post(
          _buildUri(endpoint),
          headers: _buildHeaders(),
          body: jsonEncode(body),
        )
        .timeout(_timeout);
  }

  // Updates existing information.
  Future<http.Response> put(String endpoint, {Object? body}) async {
    return await _client
        .put(
          _buildUri(endpoint),
          headers: _buildHeaders(),
          body: jsonEncode(body),
        )
        .timeout(_timeout);
  }

  // Requests the deletion of a resource.
  Future<http.Response> delete(String endpoint) async {
    return await _client
        .delete(_buildUri(endpoint), headers: _buildHeaders())
        .timeout(_timeout);
  }

  // Releases the resources used by the HTTP client.
  void close() {
    _client.close();
  }
}
