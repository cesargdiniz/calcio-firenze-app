import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

const _org = Sessao(uid: 'org1', email: 'cesar@exemplo.com');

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
  test('posição: Goleiro marca o goleiro; as outras ficam como posição de linha', () {
    const p = Pessoa(id: 'x', nome: 'X', timeId: 'SAM', numero: 4);
    final gol = p.comDados(nome: 'X', numero: 1, posicao: Posicao.goleiro);
    expect(gol.goleiro, isTrue);
    expect(gol.posicaoDeLinha, isNull);
    expect(gol.posicao, Posicao.goleiro);
    final ata = gol.comDados(nome: 'X', numero: 9, posicao: Posicao.atacante);
    expect(ata.goleiro, isFalse);
    expect(ata.posicao, Posicao.atacante);
    expect(ata.comSaida(DateTime(2027)).posicao, Posicao.atacante);
    expect(ata.comTimeENumero('JUV', 3).posicao, Posicao.atacante);
  });

  testWidgets('Times da temporada: mudar nome, número e posição de um jogador', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/gestao/times/SAM',
      sessao: _org,
      organizacao: {'org1'},
      usuarios: {'u1': _rafael},
      tela: const Size(414, 1400),
    );
    await tester.scrollUntilVisible(
      find.text('Rafael Souza'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // O e-mail de quem tem vínculo aparece no elenco.
    expect(find.textContaining('rafael@exemplo.com'), findsOneWidget);
    await tester.tap(find.text('Rafael Souza'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('campo-nome')), 'Rafael S. Souza');
    // O 10 já é de outro jogador do time: não deixa salvar.
    await tester.enterText(find.byKey(const ValueKey('campo-numero')), '10');
    await tester.pump();
    expect(find.textContaining('Já é de'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('campo-numero')), '77');
    await tester.tap(find.text('Atacante'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.widgetWithText(FilledButton, 'Salvar')),
    );
    await tester.pumpAndSettle();

    final p = gestao.temporada.dados.pessoas.firstWhere((x) => x.id == 'rafael-souza');
    expect(p.nome, 'Rafael S. Souza');
    expect(p.numero, 77);
    expect(p.posicao, Posicao.atacante);
    expect(p.goleiro, isFalse);
  });

  testWidgets('Contas vinculadas: ver o e-mail e desfazer o vínculo', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/gestao/contas',
      sessao: _org,
      organizacao: {'org1'},
      usuarios: {'u1': _rafael},
    );
    expect(find.text('rafael@exemplo.com'), findsOneWidget);
    expect(find.textContaining('Rafael Souza · Atleta'), findsOneWidget);
    await tester.tap(find.text('rafael@exemplo.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desfazer o vínculo'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Desfazer'));
    await tester.pumpAndSettle();
    expect(await gestao.observarAprovados('master-2027').first, isEmpty);
    expect(find.text('Nenhuma conta'), findsOneWidget);
  });

  testWidgets('Contas vinculadas: ligar a conta a outro jogador', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/gestao/contas',
      sessao: _org,
      organizacao: {'org1'},
      usuarios: {'u1': _rafael},
    );
    await tester.tap(find.text('rafael@exemplo.com'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ligar a outro jogador'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('escolher-time')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Juventus').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('escolher-pessoa-JUV')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('8 · Paulo Ribeiro').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();

    final u = (await gestao.observarAprovados('master-2027').first).single;
    final v = u.vinculoEm('master-2027')!;
    expect(v.pessoaId, 'paulo-ribeiro');
    expect(v.timeId, 'JUV');
    expect(v.status, StatusVinculo.aprovado);
  });
}
