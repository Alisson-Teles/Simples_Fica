import 'dart:convert';

import '../models/auth_models.dart';
import 'api_client.dart';

class AuthApi {
  final ApiClient _apiClient;

  AuthApi(this._apiClient);

  Future<AuthResponse> registrar(RegistrarRequest request) async {
    final response = await _apiClient.post(
      '/api/auth/registrar',
      body: request.toJson(),
    );

    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));

      if (json is! Map<String, dynamic>) {
        throw const ApiException(
          message: 'Resposta inesperada ao cadastrar usuário.',
        );
      }

      return AuthResponse.fromJson(json);
    } on FormatException catch (error) {
      throw ApiException(message: error.message);
    }
  }

  Future<AuthResponse> login(LoginRequest request) async {
    final response = await _apiClient.post(
      '/api/auth/login',
      body: request.toJson(),
    );

    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));

      if (json is! Map<String, dynamic>) {
        throw const ApiException(
          message: 'Resposta inesperada ao realizar login.',
        );
      }

      return AuthResponse.fromJson(json);
    } on FormatException catch (error) {
      throw ApiException(message: error.message);
    }
  }

  Future<UsuarioApi> me({String? tokenOverride}) async {
    final response = await _apiClient.get(
      '/api/auth/me',
      authenticated: true,
      tokenOverride: tokenOverride,
    );

    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));

      if (json is! Map<String, dynamic>) {
        throw const ApiException(
          message: 'Resposta inesperada ao consultar o usuário autenticado.',
        );
      }

      return UsuarioApi.fromJson(json);
    } on FormatException catch (error) {
      throw ApiException(message: error.message);
    }
  }
}
