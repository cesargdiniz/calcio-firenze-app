import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/repositories/dewson_repository.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_firenze/modules/dewson/dewson_screen.dart';
import 'package:calcio_firenze/shared/layout/tela_larga.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/dewson_test.dart' show DewsonFalso, pedir;
import 'apoio.dart';

void main() {
  final painel = MontarPainel(agora: () => TemporadaExemploRepository.agora)(montarTemporadaExemplo());
  final jogo = painel.proximosJogos.first;
  final time = painel.time(jogo.mandanteId).nome;

  Future<void> abrirTorcedor(WidgetTester tester, {DewsonRepository? dewson}) async {
    await abrirApp(tester, dewson: dewson);
    await tester.tap(find.text('Torcedor'));
    await tester.pumpAndSettle();
  }

  testWidgets('Sem Dewson configurado, não há botão', (tester) async {
    await abrirTorcedor(tester);
    expect(find.text('Pergunte ao Dewson'), findsNothing);
  });

  testWidgets('Torcedor pergunta o próximo adversário e vê cartão e artigo', (tester) async {
    final repo = DewsonFalso([
      pedir('proximo_adversario', {'time': time}),
      const RespostaTexto('Próximo jogo confirmado. Lembre: 3 amarelos suspendem (art. 69).'),
    ]);
    await abrirTorcedor(tester, dewson: repo);

    await tester.tap(find.text('Pergunte ao Dewson'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Eu sou o Dewson'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('Não envie dados pessoais'),
      200,
      scrollable: find.descendant(of: find.byType(ConversaDewson), matching: find.byType(Scrollable)).first,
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

  testWidgets('Erro do Dewson aparece na conversa, sem travar', (tester) async {
    final repo = DewsonFalso([const RespostaErro('Muitas perguntas seguidas. Espere um minutinho e tente de novo.')]);
    await abrirTorcedor(tester, dewson: repo);
    await tester.tap(find.text('Pergunte ao Dewson'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Quem lidera?');
    await tester.tap(find.byTooltip('Enviar'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Espere um minutinho'), findsOneWidget);
  });

  testWidgets('No computador abre como painel à direita', (tester) async {
    TelaLarga.forcar = true;
    addTearDown(() => TelaLarga.forcar = null);
    final repo = DewsonFalso([const RespostaTexto('A tabela está assim.')]);
    await abrirApp(tester, dewson: repo, tela: const Size(1440, 900), densidade: 1);
    await tester.tap(find.text('Torcedor'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pergunte ao Dewson'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar o Dewson'), findsOneWidget);
    await tester.tap(find.byTooltip('Fechar o Dewson'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Fechar o Dewson'), findsNothing);
  });
}
