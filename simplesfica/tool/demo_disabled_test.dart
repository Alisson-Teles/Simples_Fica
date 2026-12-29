import 'package:flutter_test/flutter_test.dart';
import 'package:git/data/contas_demo.dart';
import 'package:git/data/token_storage.dart';
import 'package:git/models/auth_models.dart';
import 'package:git/state/app_session.dart';

void main() {
  test('Explicit demo opt-out rejects local accounts', () {
    final session = AppSession(tokenStorage: InMemoryTokenStorage());
    addTearDown(session.dispose);
    expect(AppSession.demoEnabled, isFalse);
    expect(
      () => session.iniciarContaDemo(contasDemo.last),
      throwsA(isA<ApiException>()),
    );
    expect(session.ehVisitante, isTrue);
  });
}
