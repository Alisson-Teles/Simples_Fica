import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../lib/data/api_client.dart';
import '../lib/data/auth_api.dart';
import '../lib/data/contas_demo.dart';
import '../lib/data/token_storage.dart';
import '../lib/models/auth_models.dart';
import '../lib/models/conta_demo.dart';
import '../lib/models/tipo_conta.dart';
import '../lib/state/app_scope.dart';
import '../lib/state/app_session.dart';
import '../lib/widgets/auth/auth_guard.dart';

http.Response _jsonResponse(
  Object body, {
  int statusCode = 200,
}) {
  return http.Response(
    jsonEncode(body),
    statusCode,
    headers: const {'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  group('AuthModels e parseTipoUsuario', () {
    test('Deve converter tipos de usuário sem diferenciar maiúsculas', () {
      expect(parseTipoUsuario('Cliente'), TipoAcessoDemo.cliente);
      expect(parseTipoUsuario('comerciante'), TipoAcessoDemo.comerciante);
      expect(parseTipoUsuario('Admin'), TipoAcessoDemo.administrador);
      expect(parseTipoUsuario('Administrador'), TipoAcessoDemo.administrador);
    });

    test('Deve lançar FormatException para tipo inválido', () {
      expect(() => parseTipoUsuario('Desconhecido'), throwsFormatException);
    });

    test('Deve converter AuthResponse aceitando expira ou expiraEm', () {
      final expira = DateTime.utc(2030, 1, 1, 12, 0, 0);
      final resp = AuthResponse.fromJson({
        'token': 'jwt-123',
        'expira': expira.toIso8601String(),
        'usuario': {
          'id': 42,
          'nome': 'Ana Silva',
          'email': 'ana@simplesfica.com',
          'telefone': '64999990000',
          'tipo': 'Comerciante',
          'status': 'Ativo',
        },
      });

      expect(resp.token, 'jwt-123');
      expect(resp.expiraEm, expira);
      expect(resp.usuario.id, '42');
      expect(resp.usuario.tipo, TipoAcessoDemo.comerciante);
      expect(resp.usuario.estaAtivo, isTrue);
    });

    test('RegistrarRequest deve serializar Tipo corretamente', () {
      const req = RegistrarRequest(
        nome: ' João ',
        email: ' JOAO@EXEMPLO.COM ',
        telefone: ' (64) 99999-1234 ',
        senha: 'SenhaForte123!',
        tipo: TipoConta.comerciante,
      );

      final json = req.toJson();
      expect(json['nome'], 'João');
      expect(json['email'], 'joao@exemplo.com');
      expect(json['telefone'], '(64) 99999-1234');
      expect(json['tipo'], 'Comerciante');
    });
  });

  group('ApiClient e AuthApi', () {
    test('Deve enviar Authorization Bearer no /me e tratar 401', () async {
      String? headerRecebido;
      String? aviso401;

      final mockClient = MockClient((request) async {
        headerRecebido = request.headers['authorization'];
        if (request.url.path.endsWith('/api/auth/me')) {
          return _jsonResponse(
            {'detail': 'Token inválido ou expirado.'},
            statusCode: 401,
          );
        }
        return _jsonResponse({}, statusCode: 404);
      });

      final apiClient = ApiClient(
        baseUrl: 'https://api.simplesfica.test/',
        client: mockClient,
        tokenProvider: () => 'meu-jwt',
        onUnauthorized: (msg) {
          aviso401 = msg;
        },
      );

      final authApi = AuthApi(apiClient);

      await expectLater(
        () => authApi.me(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue)
              .having(
                (e) => e.message,
                'message',
                'Token inválido ou expirado.',
              ),
        ),
      );

      expect(headerRecebido, 'Bearer meu-jwt');
      expect(aviso401, 'Token inválido ou expirado.');
    });

    test('Deve extrair erro ProblemDetails 409 no registro', () async {
      final mockClient = MockClient((request) async {
        return _jsonResponse(
          {'detail': 'E-mail já cadastrado.'},
          statusCode: 409,
        );
      });

      final authApi = AuthApi(
        ApiClient(baseUrl: 'https://api.simplesfica.test', client: mockClient),
      );

      await expectLater(
        () => authApi.registrar(
          const RegistrarRequest(
            nome: 'Maria',
            email: 'maria@exemplo.com',
            telefone: '64999990000',
            senha: 'SenhaForte123!',
            tipo: TipoConta.cliente,
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isConflict, 'isConflict', isTrue)
              .having((e) => e.message, 'message', 'E-mail já cadastrado.'),
        ),
      );
    });
  });

  group('AppSession autenticação, sessão e permissões', () {
    AppSession criarSessao({
      required http.Client client,
      required InMemoryTokenStorage storage,
    }) {
      late AppSession sessao;
      final apiClient = ApiClient(
        baseUrl: 'https://api.simplesfica.test/',
        client: client,
        tokenProvider: () => sessao.token,
        onUnauthorized: (_) async {
          await storage.clear();
          sessao.encerrarAcesso();
        },
      );
      sessao = AppSession(
        apiClient: apiClient,
        authApi: AuthApi(apiClient),
        tokenStorage: storage,
      );
      return sessao;
    }

    test('Registro de comerciante autentica, salva token e não cria negócio demo',
        () async {
      final storage = InMemoryTokenStorage();
      final expira = DateTime.now().toUtc().add(const Duration(hours: 2));

      final client = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/auth/registrar');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['tipo'], 'Comerciante');

        return _jsonResponse(
          {
            'token': 'jwt-comerciante',
            'expiraEm': expira.toIso8601String(),
            'usuario': {
              'id': 10,
              'nome': 'Carlos Loja',
              'email': 'carlos@loja.com',
              'telefone': '64999998888',
              'tipo': 'Comerciante',
              'status': 'Ativo',
            },
          },
          statusCode: 201,
        );
      });

      final sessao = criarSessao(client: client, storage: storage);

      await sessao.registrar(
        const RegistrarRequest(
          nome: 'Carlos Loja',
          email: 'carlos@loja.com',
          telefone: '64999998888',
          senha: 'SenhaForte123!',
          tipo: TipoConta.comerciante,
        ),
      );

      expect(sessao.ehAutenticado, isTrue);
      expect(sessao.ehComerciante, isTrue);
      expect(sessao.ehModoDemo, isFalse);
      expect(sessao.podeAcessarAreaComerciante, isTrue);
      expect(sessao.podeAcessarAreaAdmin, isFalse);
      expect(sessao.negocios, isEmpty);
      expect(await storage.readToken(), 'jwt-comerciante');

      sessao.dispose();
    });

    test('Login 403 mantém visitante e não salva token', () async {
      final storage = InMemoryTokenStorage();

      final client = MockClient((_) async {
        return _jsonResponse(
          {'detail': 'Conta bloqueada.'},
          statusCode: 403,
        );
      });

      final sessao = criarSessao(client: client, storage: storage);

      await expectLater(
        () => sessao.login('bloqueado@exemplo.com', 'Senha123!'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.isForbidden, 'isForbidden', isTrue)
              .having((e) => e.message, 'message', 'Conta bloqueada.'),
        ),
      );

      expect(sessao.ehVisitante, isTrue);
      expect(sessao.ehAutenticado, isFalse);
      expect(await storage.readToken(), isNull);

      sessao.dispose();
    });

    test('restaurarSessao valida token salvo via GET /api/auth/me', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveSession(
        token: 'jwt-salvo',
        expiraEm: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final client = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/auth/me');
        expect(request.headers['authorization'], 'Bearer jwt-salvo');

        return _jsonResponse({
          'id': 99,
          'nome': 'Admin API',
          'email': 'admin@simplesfica.com',
          'telefone': '64988887777',
          'tipo': 'Administrador',
          'status': 'Ativo',
        });
      });

      final sessao = criarSessao(client: client, storage: storage);

      final restaurou = await sessao.restaurarSessao();

      expect(restaurou, isTrue);
      expect(sessao.ehAutenticado, isTrue);
      expect(sessao.ehAdministrador, isTrue);
      expect(sessao.podeAcessarAreaAdmin, isTrue);
      expect(sessao.podeAcessarAreaComerciante, isFalse);
      expect(sessao.perfil.nome, 'Admin API');

      await sessao.encerrarSessao();
      expect(sessao.ehVisitante, isTrue);
      expect(await storage.readToken(), isNull);

      sessao.dispose();
    });

    test('restaurarSessao limpa storage se token estiver expirado', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveSession(
        token: 'jwt-expirado',
        expiraEm: DateTime.now().toUtc().subtract(const Duration(minutes: 5)),
      );

      var chamouApi = false;
      final client = MockClient((_) async {
        chamouApi = true;
        return _jsonResponse({}, statusCode: 200);
      });

      final sessao = criarSessao(client: client, storage: storage);

      final restaurou = await sessao.restaurarSessao();

      expect(restaurou, isFalse);
      expect(chamouApi, isFalse);
      expect(sessao.ehVisitante, isTrue);
      expect(await storage.readToken(), isNull);
      expect(sessao.consumirAvisoSessao(), contains('expirou'));

      sessao.dispose();
    });

    test('restaurarSessao limpa storage quando /me retorna 401', () async {
      final storage = InMemoryTokenStorage();
      await storage.saveSession(
        token: 'jwt-revogado',
        expiraEm: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );

      final client = MockClient((_) async {
        return _jsonResponse({'detail': 'Não autorizado.'}, statusCode: 401);
      });

      final sessao = criarSessao(client: client, storage: storage);

      final restaurou = await sessao.restaurarSessao();

      expect(restaurou, isFalse);
      expect(sessao.ehVisitante, isTrue);
      expect(await storage.readToken(), isNull);
      expect(sessao.consumirAvisoSessao(), contains('expirou'));

      sessao.dispose();
    });

    test('Trocar de sessão real para demo limpa JWT em memória', () async {
      final storage = InMemoryTokenStorage();
      final client = MockClient((_) async {
        return _jsonResponse({
          'token': 'jwt-cliente',
          'expiraEm':
              DateTime.now().toUtc().add(const Duration(hours: 1)).toIso8601String(),
          'usuario': {
            'id': 7,
            'nome': 'Cliente API',
            'email': 'cliente@api.com',
            'telefone': '',
            'tipo': 'Cliente',
            'status': 'Ativo',
          },
        });
      });

      final sessao = criarSessao(client: client, storage: storage);
      await sessao.login('cliente@api.com', 'Senha123!');
      expect(sessao.ehAutenticado, isTrue);
      expect(sessao.token, 'jwt-cliente');

      final demo = buscarContaDemo('admin@simplesfica.test', 'Admin123!')!;
      sessao.iniciarContaDemo(demo);

      expect(sessao.ehAutenticado, isFalse);
      expect(sessao.ehModoDemo, isTrue);
      expect(sessao.token, isNull);
      expect(sessao.ehAdministrador, isTrue);

      sessao.dispose();
    });
  });

  group('AuthGuard widget', () {
    testWidgets('Bloqueia visitante e libera perfil permitido', (tester) async {
      final sessao = AppSession(tokenStorage: InMemoryTokenStorage());

      await tester.pumpWidget(
        AppScope(
          notifier: sessao,
          child: const MaterialApp(
            home: AuthGuard(
              perfisPermitidos: {TipoAcessoDemo.administrador},
              titulo: 'Painel',
              child: Text('Conteúdo protegido'),
            ),
          ),
        ),
      );

      expect(find.text('Conteúdo protegido'), findsNothing);
      expect(find.text('Acesso restrito'), findsOneWidget);

      sessao.iniciarContaDemo(
        buscarContaDemo('cliente@simplesfica.test', 'Cliente123!')!,
      );
      await tester.pump();

      expect(find.text('Conteúdo protegido'), findsNothing);
      expect(find.text('Permissão insuficiente'), findsOneWidget);

      sessao.iniciarContaDemo(
        buscarContaDemo('admin@simplesfica.test', 'Admin123!')!,
      );
      await tester.pump();

      expect(find.text('Conteúdo protegido'), findsOneWidget);

      sessao.dispose();
    });
  });
}
