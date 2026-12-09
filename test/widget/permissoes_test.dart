import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

const _super = Sessao(uid: 'org1', email: 'cesargdiniz@gmail.com');
const _comum = Sessao(uid: 'org1', email: 'cesar@exemplo.com');

const _rafael = Usuario(
  uid: 'u1',
  email: 'rafael@exemplo.com',
  nome: 'Rafael Souza',
  vinculos: [
    Vinculo(
      temporadaId: 'master-2027',
      pessoaId: 'rafael-souza',
      timeId: 'SAM',
      papel: Papel.atleta,
      status: StatusVinculo.aprovado,
    ),
  ],
);

void main() {
  testWidgets('só a superconta vê Permissões na Gestão', (tester) async {
    await abrirApp(tester, inicio: '/organizacao/gestao', sessao: _comum, organizacao: {'org1'});
    expect(find.text('Permissões'), findsNothing);
  });

  testWidgets('superconta dá acesso de organizador a outra conta pelo e-mail', (tester) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/gestao/permissoes',
      sessao: _super,
      organizacao: {'org1'},
      emailsDasContas: {'org1': 'cesargdiniz@gmail.com', 'u2': 'ana@exemplo.com'},
    );
    expect(find.text('cesargdiniz@gmail.com'), findsOneWidget);
    expect(find.textContaining('Superconta fixa'), findsOneWidget);

    await tester.tap(find.text('Adicionar conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('campo-email')), 'Ana@Exemplo.com');
    await tester.tap(find.widgetWithText(FilterChip, 'Livre'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();

    expect(find.text('ana@exemplo.com'), findsOneWidget);
    expect(find.text('Livre'), findsOneWidget);
  });

  testWidgets('conta que nunca entrou no app não pode ser adicionada', (tester) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/gestao/permissoes',
      sessao: _super,
      organizacao: {'org1'},
      emailsDasContas: {'org1': 'cesargdiniz@gmail.com'},
    );
    await tester.tap(find.text('Adicionar conta'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('campo-email')), 'novo@exemplo.com');
    await tester.tap(find.widgetWithText(FilterChip, 'Master'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('ainda não entrou no app'), findsOneWidget);
    expect(find.text('novo@exemplo.com'), findsNothing);
  });

  testWidgets('marcar o dirigente desmarca o anterior e muda a função da conta', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/gestao/times/SAM',
      sessao: _comum,
      organizacao: {'org1'},
      usuarios: {'u1': _rafael},
      tela: const Size(414, 1400),
    );
    final antes = gestao.temporada.dados.pessoas.where((p) => p.timeId == 'SAM' && p.dirigente);
    expect(antes.map((p) => p.id), ['sam-9']);

    await tester.scrollUntilVisible(
      find.text('Rafael Souza'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Rafael Souza'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('campo-dirigente')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, 'Salvar')),
    );
    await tester.pumpAndSettle();

    final depois = gestao.temporada.dados.pessoas.where((p) => p.timeId == 'SAM' && p.dirigente);
    expect(depois.map((p) => p.id), ['rafael-souza']);
    final u = (await gestao.observarAprovados('master-2027').first).single;
    expect(u.vinculoEm('master-2027')!.papel, Papel.dirigente);
  });
}
