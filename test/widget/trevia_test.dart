import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/repositories/trevia_repository.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_firenze/modules/trevia/botao_trevia.dart';
import 'package:calcio_firenze/modules/trevia/trevia_screen.dart';
import 'package:calcio_firenze/shared/layout/tela_larga.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/trevia_test.dart' show TreviaFalso, pedir;
import 'apoio.dart';

void main() {
  final painel = MontarPainel(agora: () => TemporadaExemploRepository.agora)(montarTemporadaExemplo());
  final jogo = painel.proximosJogos.first;
  final time = painel.time(jogo.mandanteId).nome;

  Future<void> abrirTorcedor(WidgetTester tester, {TreviaRepository? trevia}) async {
    await abrirApp(tester, trevia: trevia);
    await tester.tap(find.text('Torcedor'));
    await tester.pumpAndSettle();
  }

  testWidgets('Sem Trev.ia configurada, não há botão', (tester) async {
    await abrirTorcedor(tester);
    expect(find.byTooltip('Pergunte à Trev.ia'), findsNothing);
  });

  testWidgets('Torcedor pergunta o próximo adversário e vê cartão e artigo', (tester) async {
    final repo = TreviaFalso([
      pedir('proximo_adversario', {'time': time}),
      const RespostaTexto('Próximo jogo confirmado. Lembre: 3 amarelos suspendem (art. 69).'),
    ]);
    await abrirTorcedor(tester, trevia: repo);

    await tester.tap(find.byTooltip('Pergunte à Trev.ia'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Eu sou a Trev.ia'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Não envie dados pessoais'),
      200,
      scrollable: find.descendant(of: find.byType(ConversaTrevia), matching: find.byType(Scrollable)).first,
    );
    expect(find.textContaining('Não envie dados pessoais'), findsOneWidget);

    await tester.ensureVisible(find.text('Quem é meu próximo adversário?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quem é meu próximo adversário?'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Próximo jogo confirmado'), findsOneWidget);
    expect(find.text('Regulamento · art. 69'), findsOneWidget);
    expect(find.text('Ver jogo'), findsOneWidget);
    expect(repo.enviados, hasLength(2));
  });

  testWidgets('Erro da Trev.ia aparece na conversa, sem travar', (tester) async {
    final repo = TreviaFalso([const RespostaErro('Muitas perguntas seguidas. Espere um minutinho e tente de novo.')]);
    await abrirTorcedor(tester, trevia: repo);
    await tester.tap(find.byTooltip('Pergunte à Trev.ia'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Quem lidera?');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Espere um minutinho'), findsOneWidget);
  });

  testWidgets('No computador abre como painel à direita', (tester) async {
    TelaLarga.forcar = true;
    addTearDown(() => TelaLarga.forcar = null);
    final repo = TreviaFalso([const RespostaTexto('A tabela está assim.')]);
    await abrirApp(tester, trevia: repo, tela: const Size(1440, 900), densidade: 1);
    await tester.tap(find.text('Torcedor'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pergunte à Trev.ia'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar a Trev.ia'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar a Trev.ia'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar a Trev.ia'), findsNothing);
  });

  testWidgets('O botão da Trev.ia é redondo, arrasta e encosta na lateral', (tester) async {
    LugarBotaoTrevia.atual = LugarBotaoTrevia.padrao;
    addTearDown(() => LugarBotaoTrevia.atual = LugarBotaoTrevia.padrao);
    await abrirTorcedor(tester, trevia: TreviaFalso([const RespostaTexto('Oi.')]));
    final botao = find.byType(BotaoTrevia);
    final largura = tester.getSize(find.byType(ComTrevia)).width;
    expect(tester.getSize(botao), const Size(BotaoTrevia.diametro, BotaoTrevia.diametro));
    expect(find.text('Trev.ia'), findsOneWidget);
    expect(tester.getCenter(botao).dx, greaterThan(largura / 2));

    await tester.drag(botao, Offset(-largura * 0.7, -200));
    await tester.pumpAndSettle();
    expect(tester.getCenter(botao).dx, lessThan(largura / 2));
    expect(LugarBotaoTrevia.atual.esquerda, isTrue);
    expect(LugarBotaoTrevia.atual.altura, lessThan(1));

    // Depois de arrastar, o toque ainda abre a conversa.
    await tester.tap(botao);
    await tester.pumpAndSettle();
    expect(find.textContaining('Eu sou a Trev.ia'), findsOneWidget);
  });
}
