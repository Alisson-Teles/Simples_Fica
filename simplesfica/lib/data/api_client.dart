import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/auth_models.dart';

typedef TokenProvider = String? Function();
typedef UnauthorizedCallback = FutureOr<void> Function(String message);

class ApiClient {
  final String _baseUrl;
  final http.Client _client;
  final Duration timeout;
  final TokenProvider? tokenProvider;
  final UnauthorizedCallback? onUnauthorized;

  ApiClient({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    this.tokenProvider,
    this.onUnauthorized,
  })  : _baseUrl = baseUrl ?? const String.fromEnvironment('API_BASE_URL'),
        _client = client ?? http.Client();

  Uri _buildUri(String path) {
    final trimmed = _baseUrl.trim();
    if (trimmed.isEmpty) {
      throw const ApiException(
        message: 'API_BASE_URL não foi configurada.',
      );
    }

    final normalizedBase = trimmed.endsWith('/') ? trimmed : '$trimmed/';
    final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
    return Uri.parse(normalizedBase).resolve(normalizedPath);
  }

  Map<String, String> _headers({
    required bool autenticado,
    String? tokenOverride,
    bool comCorpoJson = false,
  }) {
    final headers = <String, String>{
      'Accept': 'application/json',
    };

    if (comCorpoJson) {
      headers['Content-Type'] = 'application/json';
    }

    if (autenticado) {
      final token = tokenOverride ?? tokenProvider?.call();
      if (token != null && token.trim().isNotEmpty) {
        headers['Authorization'] = 'Bearer ${token.trim()}';
      }
    }

    return headers;
  }

  Future<dynamic> getJson(
    String path, {
    bool autenticado = false,
    String? tokenOverride,
  }) async {
    final uri = _buildUri(path);
    final response = await _executar(() {
      return _client
          .get(
            uri,
            headers: _headers(
              autenticado: autenticado,
              tokenOverride: tokenOverride,
            ),
          )
          .timeout(timeout);
    });

    return _processarResposta(response, notificarNaoAutorizado: autenticado);
  }

  Future<dynamic> postJson(
    String path, {
    required Map<String, dynamic> body,
    bool autenticado = false,
    String? tokenOverride,
  }) async {
    final uri = _buildUri(path);
    final response = await _executar(() {
      return _client
          .post(
            uri,
            headers: _headers(
              autenticado: autenticado,
              tokenOverride: tokenOverride,
              comCorpoJson: true,
            ),
            body: jsonEncode(body),
          )
          .timeout(timeout);
    });

    return _processarResposta(response, notificarNaoAutorizado: autenticado);
  }

  Future<http.Response> _executar(Future<http.Response> Function() req) async {
    try {
      return await req();
    } on TimeoutException {
      throw const ApiException(
        message: 'Tempo limite esgotado ao conectar com a API.',
      );
    } on http.ClientException {
      throw const ApiException(
        message: 'Não foi possível conectar ao servidor.',
      );
    }
  }

  Future<dynamic> _processarResposta(
    http.Response response, {
    required bool notificarNaoAutorizado,
  }) async {
    final status = response.statusCode;
    final bodyText =
        response.bodyBytes.isEmpty ? '' : utf8.decode(response.bodyBytes);

    if (status >= 200 && status < 300) {
      if (bodyText.trim().isEmpty) return null;
      return jsonDecode(bodyText);
    }

    final mensagem = _extrairMensagemErro(status, bodyText);

    if (status == 401 && notificarNaoAutorizado && onUnauthorized != null) {
      await onUnauthorized!(mensagem);
    }

    throw ApiException(
      statusCode: status,
      message: mensagem,
    );
  }

  String _extrairMensagemErro(int status, String bodyText) {
    if (bodyText.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(bodyText);
        if (decoded is Map<String, dynamic>) {
          final detail = decoded['detail'];
          if (detail is String && detail.trim().isNotEmpty) {
            return detail.trim();
          }

          final errors = decoded['errors'];
          if (errors is Map<String, dynamic> && errors.isNotEmpty) {
            final mensagens = <String>[];
            for (final entry in errors.values) {
              if (entry is List) {
                for (final item in entry) {
                  if (item is String && item.trim().isNotEmpty) {
                    mensagens.add(item.trim());
                  }
                }
              }
            }
            if (mensagens.isNotEmpty) {
              return mensagens.join(' ');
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
        // Corpo não é JSON; usa mensagem padrão pelo status HTTP.
      }
    }

    switch (status) {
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
        return 'Erro inesperado na API (HTTP $status).';
    }
  }
}
