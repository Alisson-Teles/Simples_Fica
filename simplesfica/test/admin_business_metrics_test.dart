import 'package:git/data/contas_demo.dart';
import 'package:git/data/token_storage.dart';
import 'package:git/state/app_session.dart';
import 'package:git/state/app_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:git/models/admin_demo_models.dart';
import 'package:git/models/detalhes_estabelecimento.dart';
import 'package:git/state/admin_business_metrics.dart';
import 'package:git/state/admin_demo_state.dart';
import 'package:git/theme/app_theme.dart';
import 'package:git/views/admin/admin_dashboard_view.dart';
import 'package:git/views/admin/business_management_view.dart';

void main() {
  group('Classificação administrativa', () {
    test('Deve contar os tipos sem duplicidade', () {
      final estado = AdminDemoState();

      expect(estado.totalComerciantesPrestadores, 5);
      expect(estado.somenteComerciantes, 2);
      expect(estado.somentePrestadores, 2);
      expect(estado.comerciantesEPrestadores, 1);
      expect(estado.negociosSemOfertas, 0);

      expect(
        estado.somenteComerciantes +
            estado.somentePrestadores +
            estado.comerciantesEPrestadores,
        estado.totalComerciantesPrestadores,
      );

      estado.dispose();
    });

    test('Tech Cell deve pertencer a Ambos', () {
      final estado = AdminDemoState();

      final techCell = estado.negocioPorId(2)!;

      expect(estado.atuacaoDe(techCell), TipoAtuacao.ambos);

      expect(
        estado.correspondeFiltroAtuacao(
          techCell,
          FiltroAtuacaoAdmin.somenteComerciantes,
        ),
        isFalse,
      );

      expect(
        estado.correspondeFiltroAtuacao(techCell, FiltroAtuacaoAdmin.ambos),
        isTrue,
      );

      estado.dispose();
    });

    test('Suspensos devem manter classificação', () {
      final estado = AdminDemoState();

      expect(estado.negociosSuspensos, 1);

      final barbearia = estado.negocioPorId(3)!;

      expect(barbearia.status, StatusNegocioAdmin.suspenso);

      expect(estado.atuacaoDe(barbearia), TipoAtuacao.servicos);

      final filtrados = estado.filtrarNegocios(
        atuacao: FiltroAtuacaoAdmin.somentePrestadores,
        status: StatusNegocioAdmin.suspenso,
      );

      expect(filtrados.length, 1);
      expect(filtrados.first.nome, 'Barbearia Moderna');

      estado.dispose();
    });

    test('Suspender não altera contagem por atuação', () {
      final estado = AdminDemoState();

      final comerciantesAntes = estado.somenteComerciantes;

      final suspensosAntes = estado.negociosSuspensos;

      estado.alterarStatusNegocio(1, StatusNegocioAdmin.suspenso);

      expect(estado.somenteComerciantes, comerciantesAntes);

      expect(estado.negociosSuspensos, suspensosAntes + 1);

      estado.dispose();
    });

    test('Reativar deve reduzir suspensos', () {
      final estado = AdminDemoState();

      estado.alterarStatusNegocio(3, StatusNegocioAdmin.ativo);

      expect(estado.negociosSuspensos, 0);
      expect(estado.negociosAtivos, 4);
      expect(estado.somentePrestadores, 2);

      estado.dispose();
    });
  });

  group('Navegação pelo Dashboard', () {
    testWidgets('Somente prestadores abre lista filtrada', (tester) async {
      final session = AppSession(tokenStorage: InMemoryTokenStorage())
        ..iniciarContaDemo(contasDemo.last);
      await tester.pumpWidget(
        AppScope(
          notifier: session,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: AdminDashboardView(estado: session.administracao),
          ),
        ),
      );
      final indicador = find.text('Somente prestadores');

      // Scrolls the dashboard until the indicator becomes visible.
      await tester.scrollUntilVisible(
        indicador,
        200.0,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.pumpAndSettle();

      expect(indicador, findsOneWidget);

      await tester.tap(indicador);
      await tester.pumpAndSettle();

      // Confirms that the expected management screen was opened.
      expect(find.byType(BusinessManagementView), findsOneWidget);

      expect(find.text('Estabelecimentos'), findsOneWidget);

      // Confirms that the correct initial filters were received.
      final managementView = tester.widget<BusinessManagementView>(
        find.byType(BusinessManagementView),
      );

      expect(
        managementView.filtroAtuacaoInicial,
        FiltroAtuacaoAdmin.somentePrestadores,
      );

      expect(managementView.filtroStatusInicial, 'todos');

      // Selects only the vertical scrollable area.
      final businessList = find.descendant(
        of: find.byType(BusinessManagementView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );

      // Ensures that exactly one scrollable area was found.
      expect(businessList, findsOneWidget);

      // Scrolls until the filtered result count becomes visible.
      await tester.scrollUntilVisible(
        find.text('2 negócio(s) encontrado(s)'),
        200.0,
        scrollable: businessList,
      );

      expect(find.text('2 negócio(s) encontrado(s)'), findsOneWidget);

      // Scrolls until the first expected business becomes visible.
      await tester.scrollUntilVisible(
        find.text('Barbearia Moderna'),
        200.0,
        scrollable: businessList,
      );

      expect(find.text('Barbearia Moderna'), findsOneWidget);

      // Scrolls until the second expected business becomes visible.
      await tester.scrollUntilVisible(
        find.text('Oficina Rápida'),
        200.0,
        scrollable: businessList,
      );

      expect(find.text('Oficina Rápida'), findsOneWidget);

      expect(find.text('Café da Praça'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());

      session.dispose();
    });

    testWidgets('Suspensos abre lista apenas de suspensos', (tester) async {
      final session = AppSession(tokenStorage: InMemoryTokenStorage())
        ..iniciarContaDemo(contasDemo.last);
      await tester.pumpWidget(
        AppScope(
          notifier: session,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: AdminDashboardView(estado: session.administracao),
          ),
        ),
      );
      final indicador = find.text('Suspensos');

      // Scrolls the dashboard until the indicator becomes visible.
      await tester.scrollUntilVisible(
        indicador,
        200.0,
        scrollable: find.byType(Scrollable).first,
      );

      await tester.pumpAndSettle();

      expect(indicador, findsOneWidget);

      await tester.tap(indicador);
      await tester.pumpAndSettle();

      // Confirms that the expected management screen was opened.
      expect(find.byType(BusinessManagementView), findsOneWidget);

      // Confirms that the correct initial filters were received.
      final managementView = tester.widget<BusinessManagementView>(
        find.byType(BusinessManagementView),
      );

      expect(managementView.filtroStatusInicial, 'suspenso');

      expect(managementView.filtroAtuacaoInicial, FiltroAtuacaoAdmin.todos);

      // Selects only the vertical scrollable area.
      final businessList = find.descendant(
        of: find.byType(BusinessManagementView),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Scrollable &&
              widget.axisDirection == AxisDirection.down,
        ),
      );

      // Ensures that exactly one scrollable area was found.
      expect(businessList, findsOneWidget);

      // Confirms the number of filtered businesses.
      await tester.scrollUntilVisible(
        find.text('1 negócio(s) encontrado(s)'),
        200.0,
        scrollable: businessList,
      );

      expect(find.text('1 negócio(s) encontrado(s)'), findsOneWidget);

      // Scrolls until the suspended business becomes visible.
      await tester.scrollUntilVisible(
        find.text('Barbearia Moderna'),
        200.0,
        scrollable: businessList,
      );

      expect(find.text('Barbearia Moderna'), findsOneWidget);

      expect(find.text('Tech Cell'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());

      session.dispose();
    });
  });
}
