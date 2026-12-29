import 'conta_demo.dart';
import 'tipo_conta.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;

  const ApiException({this.statusCode, required this.message});

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isConflict => statusCode == 409;
  bool get isTooManyRequests => statusCode == 429;

  @override
  String toString() => message;
}

class UsuarioApi {
  final String id;
  final String nome;
  final String email;
  final String telefone;
  final TipoAcessoDemo tipo;
  final String status;

  const UsuarioApi({
    required this.id,
    required this.nome,
    required this.email,
    required this.telefone,
    required this.tipo,
    required this.status,
  });

  bool get estaAtivo => status.toLowerCase() == 'ativo';

  factory UsuarioApi.fromJson(Map<String, dynamic> json) {
    final idRaw = json['id'];
    final nomeRaw = json['nome'];
    final emailRaw = json['email'];
    final telefoneRaw = json['telefone'];
    final tipoRaw = json['tipo'];
    final statusRaw = json['status'];

    if ((idRaw is! int && idRaw is! String) ||
        idRaw.toString().trim().isEmpty ||
        nomeRaw is! String ||
        nomeRaw.trim().isEmpty ||
        emailRaw is! String ||
        emailRaw.trim().isEmpty ||
        statusRaw is! String ||
        statusRaw.trim().isEmpty) {
      throw const FormatException(
        'Resposta de usuário inválida retornada pela API.',
      );
    }

    return UsuarioApi(
      id: idRaw.toString(),
      nome: nomeRaw.trim(),
      email: emailRaw.trim(),
      telefone: telefoneRaw is String ? telefoneRaw.trim() : '',
      tipo: parseTipoUsuario(tipoRaw),
      status: statusRaw.trim(),
    );
  }
}

TipoAcessoDemo parseTipoUsuario(dynamic valor) {
  if (valor is String) {
    final normalizado = valor.trim().toLowerCase();
    switch (normalizado) {
      case 'cliente':
        return TipoAcessoDemo.cliente;
      case 'comerciante':
        return TipoAcessoDemo.comerciante;
      case 'admin':
      case 'administrador':
        return TipoAcessoDemo.administrador;
      case 'visitante':
        return TipoAcessoDemo.visitante;
    }
  }

  throw FormatException('Tipo de usuário não suportado: $valor');
}

String tipoContaParaApi(TipoConta tipo) {
  switch (tipo) {
    case TipoConta.cliente:
      return 'Cliente';
    case TipoConta.comerciante:
      return 'Comerciante';
  }
}

class AuthResponse {
  final String token;
  final DateTime? expiraEm;
  final UsuarioApi usuario;

  const AuthResponse({
    required this.token,
    required this.expiraEm,
    required this.usuario,
  });

  factory AuthResponse.fromJson(Map<String, dynamic> json) {
    final tokenRaw = json['token'];
    final usuarioRaw = json['usuario'];

    if (tokenRaw is! String ||
        tokenRaw.trim().isEmpty ||
        usuarioRaw is! Map<String, dynamic>) {
      throw const FormatException(
        'Resposta de autenticação inválida retornada pela API.',
      );
    }

    final expiraRaw = json['expiraEm'] ?? json['expira'] ?? json['expiresAt'];
    DateTime? expiraEm;
    if (expiraRaw is String && expiraRaw.trim().isNotEmpty) {
      expiraEm = DateTime.tryParse(expiraRaw)?.toUtc();
    }

    return AuthResponse(
      token: tokenRaw.trim(),
      expiraEm: expiraEm,
      usuario: UsuarioApi.fromJson(usuarioRaw),
    );
  }
}

class LoginRequest {
  final String email;
  final String senha;

  const LoginRequest({required this.email, required this.senha});

  Map<String, dynamic> toJson() {
    return {'email': email.trim().toLowerCase(), 'senha': senha};
  }
}

class RegistrarRequest {
  final String nome;
  final String email;
  final String telefone;
  final String senha;
  final TipoConta tipo;

  const RegistrarRequest({
    required this.nome,
    required this.email,
    required this.telefone,
    required this.senha,
    required this.tipo,
  });

  Map<String, dynamic> toJson() {
    return {
      'nome': nome.trim(),
      'email': email.trim().toLowerCase(),
      'telefone': telefone.trim(),
      'senha': senha,
      'tipo': tipoContaParaApi(tipo),
    };
  }
}
