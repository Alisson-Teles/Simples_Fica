import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:git/data/contas_demo.dart';
import 'package:git/data/token_storage.dart';
import 'package:git/models/auth_models.dart';
import 'package:git/models/conta_demo.dart';
import 'package:git/state/app_scope.dart';
import 'package:git/state/app_session.dart';
import 'package:git/views/account/edit_profile_view.dart';
import 'package:git/views/admin/business_management_view.dart';
import 'package:git/views/merchant/offering_form_view.dart';
import 'package:git/views/merchant/sales_view.dart';
import 'package:git/widgets/auth/auth_guard.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response loginResponse({
  int id = 1,
  Duration? lifetime = const Duration(hours: 1),
}) => http.Response(
  jsonEncode({
    'token': 'token-$id',
    if (lifetime != null)
      'expiraEm': DateTime.now().toUtc().add(lifetime).toIso8601String(),
    'usuario': {
      'id': id,
      'nome': 'Test',
      'email': 'a@example.org',
      'tipo': 'Comerciante',
      'status': 'Ativo',
    },
  }),
  200,
);

class SlowStorage extends InMemoryTokenStorage {
  final started = Completer<void>();
  final release = Completer<void>();
  @override
  Future<void> saveSession({required String token, DateTime? expiraEm}) async {
    started.complete();
    await release.future;
    await super.saveSession(token: token, expiraEm: expiraEm);
  }
}

class BrokenStorage extends InMemoryTokenStorage {
  @override
  Future<void> clear() async => throw StateError('unavailable');
}

void main() {
  final denied = throwsA(
    isA<ApiException>().having((e) => e.statusCode, 'status', 403),
  );
  final cancelled = throwsA(isA<ApiException>());
  AppSession create({MockClient? transport, TokenStorage? storage}) {
    final session = AppSession(
      baseUrl: 'https://service.example.test',
      transport: transport ?? MockClient((_) async => loginResponse()),
      tokenStorage: storage ?? InMemoryTokenStorage(),
    );
    addTearDown(session.dispose);
    return session;
  }

  test('Guest cannot edit profiles, change the catalog or record sales', () {
    final session = create();
    expect(() => session.atualizarPerfil(session.perfil), denied);
    expect(() => session.administracao.alterarPublicacao(1, false), denied);
    expect(() => session.registrarVenda(100, 1000, 1), denied);
    expect(() => session.removerNegocio(100), denied);
    expect(() => session.alternarPreviaAnuncio(100), denied);
  });

  test(
    'Demo roles cannot grant API permissions or change another role’s data',
    () {
      final s = create()..iniciarContaDemo(contasDemo[1]);
      final business = s.negocios.single;
      expect(() => s.administracao.alterarPublicacao(100, true), denied);
      expect(s.temPermissaoAutenticada({TipoAcessoDemo.comerciante}), isFalse);
      s.iniciarContaDemo(contasDemo.last);
      expect(s.negocios, isEmpty);
      expect(s.vendasDoNegocio(100), isEmpty);
      expect(() => s.cadastrarNegocio(business), denied);
      expect(() => s.atualizarNegocio(business), denied);
      expect(() => s.salvarOferta(100, business.ofertas.first), denied);
      expect(() => s.excluirOferta(100, 1000), denied);
      expect(() => s.alterarStatusOferta(100, 1000), denied);
      expect(() => s.substituirOfertas(100, []), denied);
      s.iniciarContaDemo(contasDemo.first);
      expect(() => s.administracao.alterarPublicacao(100, true), denied);
    },
  );

  test('Demo credentials cannot reach the API', () async {
    var calls = 0;
    final s = create(
      transport: MockClient((_) async {
        calls++;
        return loginResponse();
      }),
    );
    await expectLater(
      s.login(contasDemo.first.email, contasDemo.first.senha),
      cancelled,
    );
    s.iniciarContaDemo(contasDemo.last);
    await expectLater(
      s.apiClient.get('/private', authenticated: true),
      cancelled,
    );
    await expectLater(
      s.apiClient.get(
        '/private',
        authenticated: true,
        tokenOverride: 'ignored',
      ),
      denied,
    );
    expect(calls, 0);
  });

  test(
    'Real accounts and demo accounts have separate local catalogs',
    () async {
      var id = 0;
      final s = create(
        transport: MockClient((_) async => loginResponse(id: ++id)),
      );
      s.iniciarContaDemo(contasDemo[1]);
      final business = s.negocios.single;
      final previous = s.administracao;
      await s.login('a@example.org', 'test');
      expect(s.negocios, isEmpty);
      expect(() => previous.alterarPublicacao(100, true), denied);
      s.cadastrarNegocio(business);
      s.toggleFavorite(2);
      await s.encerrarSessao();
      await s.login('b@example.org', 'test');
      expect(s.negocios, isEmpty);
      expect(s.favoritos, isEmpty);
      expect(s.vendasDoNegocio(100), isEmpty);
    },
  );

  test(
    'Concurrent login is rejected and logout wins over pending login',
    () async {
      final pending = Completer<http.Response>();
      final storage = InMemoryTokenStorage();
      final s = create(
        storage: storage,
        transport: MockClient((_) => pending.future),
      );
      final first = s.login('a@example.org', 'test');
      await expectLater(s.login('b@example.org', 'test'), cancelled);
      await s.encerrarSessao();
      pending.complete(loginResponse());
      await expectLater(first, cancelled);
      expect(await storage.readToken(), isNull);
      expect(s.ehVisitante, isTrue);
    },
  );

  test('Logout during persistence clears the late write', () async {
    final storage = SlowStorage();
    final s = create(storage: storage);
    final first = expectLater(s.login('a@example.org', 'test'), cancelled);
    await storage.started.future;
    final exit = s.encerrarSessao();
    storage.release.complete();
    await Future.wait([exit, first]);
    expect(await storage.readToken(), isNull);
    expect(s.token, isNull);
  });

  test('A late authenticated 401 cannot log out a new session', () async {
    final started = Completer<void>();
    final response = Completer<http.Response>();
    final s = create(
      transport: MockClient((request) async {
        if (request.method == 'POST') return loginResponse();
        started.complete();
        return response.future;
      }),
    );
    await s.login('a@example.org', 'test');
    final refresh = s.atualizarUsuarioAutenticado();
    await started.future;
    await s.encerrarSessao();
    await s.login('a@example.org', 'test');
    response.complete(http.Response('', 401));
    await expectLater(refresh, cancelled);
    expect(s.ehAutenticado, isTrue);
  });

  test('A delayed restore cannot replace a demo session', () async {
    final storage = InMemoryTokenStorage();
    await storage.saveSession(
      token: 'stored',
      expiraEm: DateTime.now().add(const Duration(hours: 1)),
    );
    final started = Completer<void>();
    final response = Completer<http.Response>();
    final s = create(
      storage: storage,
      transport: MockClient((_) async {
        started.complete();
        return response.future;
      }),
    );
    final restore = s.restaurarSessao();
    await started.future;
    expect(await s.restaurarSessao(), isFalse);
    s.iniciarContaDemo(contasDemo.last);
    response.complete(http.Response('', 401));
    expect(await restore, isFalse);
    expect(s.ehModoDemo, isTrue);
    expect(s.restaurandoSessao, isFalse);
    expect(await storage.readToken(), isNull);
  });

  test('Storage failure leaves no active in-memory credentials', () async {
    final s = create(storage: BrokenStorage());
    await s.login('a@example.org', 'test');
    await s.encerrarSessao();
    expect(s.token, isNull);
    expect(s.avisoSessao, contains('armazenamento'));
  });

  test('Missing or expired validity never creates a session', () async {
    for (final lifetime in [null, const Duration(seconds: -1)]) {
      final s = create(
        transport: MockClient((_) async => loginResponse(lifetime: lifetime)),
      );
      await expectLater(s.login('a@example.org', 'test'), cancelled);
      expect(s.podeAcessarAreaComerciante, isFalse);
    }
  });

  test('Timer revokes access and cleans storage', () async {
    final storage = InMemoryTokenStorage();
    final s = create(
      storage: storage,
      transport: MockClient(
        (_) async => loginResponse(lifetime: const Duration(milliseconds: 250)),
      ),
    );
    final expired = Completer<void>();
    s.addListener(() {
      if (s.ehVisitante && !expired.isCompleted) expired.complete();
    });
    await s.login('a@example.org', 'test');
    await expired.future.timeout(const Duration(seconds: 3));
    await s.validateSessionExpiration();
    expect(s.token, isNull);
    expect(await storage.readToken(), isNull);
  });

  testWidgets('Protected secondary views deny direct guest access', (
    tester,
  ) async {
    final s = create();
    for (final view in [
      BusinessManagementView(estado: s.administracao),
      const SalesView(negocioId: 100),
      const OfferingFormView(),
      EditProfileView(perfil: s.perfil),
    ]) {
      await tester.pumpWidget(
        AppScope(
          notifier: s,
          child: MaterialApp(home: view),
        ),
      );
      expect(find.text('Acesso restrito'), findsOneWidget);
    }
  });

  testWidgets('Admin list closes on logout', (tester) async {
    final s = create()..iniciarContaDemo(contasDemo.last);
    await tester.pumpWidget(
      AppScope(
        notifier: s,
        child: MaterialApp(
          home: BusinessManagementView(estado: s.administracao),
        ),
      ),
    );
    expect(find.text('Estabelecimentos'), findsOneWidget);
    await s.encerrarSessao();
    await tester.pumpAndSettle();
    expect(find.text('Acesso restrito'), findsOneWidget);
    expect(find.text('Estabelecimentos'), findsNothing);
  });

  testWidgets('Old form is blocked after same-role reentry', (tester) async {
    final s = create()..iniciarContaDemo(contasDemo.first);
    await tester.pumpWidget(
      AppScope(
        notifier: s,
        child: MaterialApp(
          home: AuthGuard(
            sessionVersion: s.sessionVersion,
            perfisPermitidos: const {TipoAcessoDemo.cliente},
            titulo: 'Perfil',
            child: const Text('private'),
          ),
        ),
      ),
    );
    expect(find.text('private'), findsOneWidget);
    s.iniciarContaDemo(contasDemo.first);
    await tester.pumpAndSettle();
    expect(find.text('private'), findsNothing);
  });

  test('Resume rechecks wall time before the scheduled timer fires', () async {
    var now = DateTime.now().toUtc();
    final storage = InMemoryTokenStorage();
    final session = AppSession(
      clock: () => now,
      tokenStorage: storage,
      baseUrl: 'https://api.example.test',
      transport: MockClient((_) async => loginResponse()),
    );
    addTearDown(session.dispose);
    await session.login('a@example.org', 'test');
    now = now.add(const Duration(hours: 2));
    expect(session.token, isNull);
    expect(session.podeAcessarAreaComerciante, isFalse);
    await session.validateSessionExpiration();
    expect(session.ehVisitante, isTrue);
    expect(await storage.readToken(), isNull);
  });

  test('Disposing a session ignores a pending login', () async {
    final storage = InMemoryTokenStorage();
    final pending = Completer<http.Response>();
    final session = AppSession(
      tokenStorage: storage,
      baseUrl: 'https://api.example.test',
      transport: MockClient((_) => pending.future),
    );
    final login = session.login('a@example.org', 'test');
    session.dispose();
    pending.complete(loginResponse());
    await expectLater(login, cancelled);
    expect(await storage.readToken(), isNull);
  });

  test('An invalid account status never defaults to active', () {
    expect(
      () => UsuarioApi.fromJson({
        'id': 1,
        'nome': 'Demo',
        'email': 'a@example.org',
        'tipo': 'Administrador',
      }),
      throwsFormatException,
    );
  });

  testWidgets('Real authorization refuses an administrator in demo mode', (
    tester,
  ) async {
    final session = create()..iniciarContaDemo(contasDemo.last);
    await tester.pumpWidget(
      AppScope(
        notifier: session,
        child: const MaterialApp(
          home: AuthGuard(
            perfisPermitidos: {TipoAcessoDemo.administrador},
            exigirAutenticacaoReal: true,
            titulo: 'Painel',
            child: Text('protected'),
          ),
        ),
      ),
    );
    expect(find.text('protected'), findsNothing);
    expect(find.text('Permissão insuficiente'), findsOneWidget);
  });
}
