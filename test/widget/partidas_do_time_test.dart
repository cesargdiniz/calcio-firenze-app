import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/modules/torcedor/widgets/partidas_do_time.dart';
import 'package:calcio_firenze/shared/widgets/card_jogo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

void main() {
  testWidgets('tela do time: aba Partidas lista só os jogos do time, por turno', (tester) async {
    await abrirApp(tester, inicio: '/time/SAM?aba=partidas', tela: const Size(414, 4000));
    final dados = montarTemporadaExemplo();
    final doSam = dados.partidas.where((p) => p.mandanteId == 'SAM' || p.visitanteId == 'SAM');
    expect(doSam, isNotEmpty);

    expect(find.text('Todas'), findsOneWidget);
    expect(find.byType(CardJogo), findsNWidgets(doSam.length));
    for (final p in doSam) {
      expect(find.byKey(ValueKey('partida-${p.id}')), findsOneWidget);
    }

    final turno1 = doSam.where((p) => FiltroPartidas.grupoDe(p) == FiltroPartidas.turno1);
    await tester.tap(find.text('1º turno').first);
    await tester.pumpAndSettle();
    expect(find.byType(CardJogo), findsNWidgets(turno1.length));
  });

  testWidgets('tela do time abre na aba Time e troca para Partidas', (tester) async {
    await abrirApp(tester, inicio: '/time/SAM', tela: const Size(414, 2000));
    expect(find.text('Elenco'), findsOneWidget);
    expect(find.byType(CardJogo), findsNothing);
    await tester.tap(find.text('Partidas'));
    await tester.pumpAndSettle();
    expect(find.byType(CardJogo), findsWidgets);
  });

  testWidgets('tocar num jogo abre o detalhe da partida', (tester) async {
    await abrirApp(tester, inicio: '/time/SAM?aba=partidas', tela: const Size(414, 2000));
    expect(find.byKey(const ValueKey('abas-time')), findsOneWidget);
    await tester.tap(find.byType(CardJogo).first);
    await tester.pumpAndSettle();
    // Saiu da tela do time (sem as abas) e foi para o detalhe da partida.
    expect(find.byKey(const ValueKey('abas-time')), findsNothing);
    expect(find.text('Jogos'), findsWidgets);
  });
}
