import '../models/auth_models.dart';
import 'api_client.dart';

class AuthApi {
  final ApiClient _apiClient;

  AuthApi(this._apiClient);

  Future<AuthResponse> registrar(RegistrarRequest request) async {
    final json = await _apiClient.postJson(
      'api/auth/registrar',
      body: request.toJson(),
    );

    if (json is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Resposta inesperada ao cadastrar usuário.',
      );
    }

    try {
      return AuthResponse.fromJson(json);
    } on FormatException catch (e) {
      throw ApiException(message: e.message);
    }
  }

  Future<AuthResponse> login(LoginRequest request) async {
    final json = await _apiClient.postJson(
      'api/auth/login',
      body: request.toJson(),
    );

    if (json is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Resposta inesperada ao realizar login.',
      );
    }

    try {
      return AuthResponse.fromJson(json);
    } on FormatException catch (e) {
      throw ApiException(message: e.message);
    }
  }

  Future<UsuarioApi> me({String? tokenOverride}) async {
    final json = await _apiClient.getJson(
      'api/auth/me',
      autenticado: true,
      tokenOverride: tokenOverride,
    );

    if (json is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Resposta inesperada ao consultar o usuário autenticado.',
      );
    }

    try {
      return UsuarioApi.fromJson(json);
    } on FormatException catch (e) {
      throw ApiException(message: e.message);
    }
  }
}
