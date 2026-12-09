import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

const _sessao = Sessao(uid: 'u1', email: 'rafael@exemplo.com');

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
  testWidgets('atleta com vínculo muda o próprio nome, número e posição', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/participante/perfil',
      sessao: _sessao,
      usuarios: {'u1': _rafael},
    );
    await tester.tap(find.byKey(const ValueKey('meus-dados')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const ValueKey('meu-nome')), 'Rafael de Souza');
    // O 10 já é de um colega: não deixa salvar.
    await tester.enterText(find.byKey(const ValueKey('meu-numero')), '10');
    await tester.pump();
    expect(find.textContaining('Já é de'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('meu-numero')), '77');
    await tester.tap(find.text('Meio-campo'));
    await tester.pumpAndSettle();
    // Goleiro não aparece: continua com a Organização.
    expect(find.widgetWithText(ChoiceChip, 'Goleiro'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Salvar'));
    await tester.pumpAndSettle();

    final p = gestao.temporada.dados.pessoas.firstWhere((x) => x.id == 'rafael-souza');
    expect(p.nome, 'Rafael de Souza');
    expect(p.numero, 77);
    expect(p.posicao, Posicao.meioCampo);
    expect(p.goleiro, isFalse);
  });

  testWidgets('Gestão: grupos por assunto; calendário e permissões só para superconta', (
    tester,
  ) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/gestao',
      sessao: const Sessao(uid: 'org1', email: 'cesar@exemplo.com'),
      organizacao: {'org1'},
      tela: const Size(414, 2400),
    );
    for (final t in ['Times e elencos', 'Regulamento', 'Acessos', 'Histórico', 'Conta']) {
      expect(find.text(t), findsWidgets, reason: t);
    }
    expect(find.text('Governança'), findsNothing);
    expect(find.text('Rearranjar calendário'), findsNothing);
    expect(find.text('Permissões'), findsNothing);
  });

  testWidgets('Gestão da superconta tem Calendário e Permissões', (tester) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/gestao',
      sessao: const Sessao(uid: 'org1', email: 'cesargdiniz@gmail.com'),
      organizacao: {'org1'},
      tela: const Size(414, 2400),
    );
    expect(find.text('Calendário'), findsWidgets);
    expect(find.text('Rearranjar calendário'), findsOneWidget);
    expect(find.text('Permissões'), findsOneWidget);
  });
}
