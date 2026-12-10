import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/modules/torcedor/widgets/partidas_do_time.dart';
import 'package:calcio_firenze/shared/widgets/card_jogo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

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
  final doSam = partidasDoTime(montarTemporadaExemplo().partidas, 'SAM');

  testWidgets('Jogos › Por time: escolhe o time e vê todos os jogos dele', (tester) async {
    await abrirApp(tester, inicio: '/torcedor/jogos', tela: const Size(414, 6000));
    await tester.tap(find.text('Por time'));
    await tester.pumpAndSettle();
    expect(find.text('Escolha o time'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('time-SAM')));
    await tester.pumpAndSettle();
    expect(doSam, isNotEmpty);
    expect(find.byType(CardJogo), findsNWidgets(doSam.length));
    for (final p in doSam) {
      expect(find.byKey(ValueKey('partida-${p.id}')), findsOneWidget);
    }
    final turno1 = doSam.where((p) => FiltroPartidas.grupoDe(p) == FiltroPartidas.turno1);
    if (doSam.any((p) => FiltroPartidas.grupoDe(p) != FiltroPartidas.turno1)) {
      await tester.tap(find.text('1º turno').first);
      await tester.pumpAndSettle();
      expect(find.byType(CardJogo), findsNWidgets(turno1.length));
    }
  });

  testWidgets('participante: Por time abre no time dele e o jogo abre a súmula', (tester) async {
    await abrirApp(
      tester,
      inicio: '/participante/jogos',
      sessao: const Sessao(uid: 'u1', email: 'rafael@exemplo.com'),
      usuarios: {'u1': _rafael},
      tela: const Size(414, 6000),
    );
    await tester.tap(find.text('Por time'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('cabecalho-time-jogos')),
        matching: find.text('Sampdoria'),
      ),
      findsOneWidget,
    );
    expect(find.byType(CardJogo), findsNWidgets(doSam.length));
    await tester.tap(find.byKey(ValueKey('partida-${doSam.first.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('modo-jogos')), findsNothing);
  });

  testWidgets('Organização também tem Jogos › Por time', (tester) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/jogos',
      sessao: const Sessao(uid: 'org1', email: 'cesar@exemplo.com'),
      organizacao: {'org1'},
    );
    await tester.tap(find.text('Por time'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('escolher-time-jogos')), findsOneWidget);
  });

  testWidgets('no celular (iPhone 15 Pro), os 10 times cabem em 2 fileiras de 5', (tester) async {
    await abrirApp(tester, inicio: '/torcedor/jogos', tela: const Size(393, 852));
    await tester.tap(find.text('Por time'));
    await tester.pumpAndSettle();
    final ys = <double>{
      for (final e in find.byWidgetPredicate((w) => w.key is ValueKey<String> &&
          (w.key! as ValueKey<String>).value.startsWith('time-')).evaluate())
        tester.getTopLeft(find.byWidget(e.widget)).dy,
    };
    expect(ys.length, 2);
  });

  test('resultado para o time: gols e, no empate do mata-mata, pênaltis', () {
    final jogos = montarTemporadaExemplo().partidas.where((p) => p.encerrada).toList();
    final p = jogos.first;
    final r = resultadoPara(p, p.mandanteId);
    expect(r, isNotNull);
    expect(resultadoPara(p, p.visitanteId), -r!);
  });
}
