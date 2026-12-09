import 'dart:math';

import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/domain/usecases/gerar_calendario.dart';
import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'apoio.dart';

const _org = Sessao(uid: 'org1', email: 'cesar@exemplo.com');

/// Temporada "real": elencos de exemplo e o 1º turno sorteado, sem súmulas.
DadosTemporada _real({List<Partida> Function(List<Partida>)? ajustar}) {
  final exemplo = montarTemporadaExemplo();
  var partidas = const GerarCalendario()(
    turno: 1,
    times: [for (final t in exemplo.times) t.id],
    horarios: horariosMaster2027[1]!,
    sorteio: Random(1),
  );
  if (ajustar != null) partidas = ajustar(partidas);
  return DadosTemporada(
    id: 'master-2027',
    nome: exemplo.nome,
    local: exemplo.local,
    times: exemplo.times,
    pessoas: exemplo.pessoas,
    partidas: partidas,
  );
}

void main() {
  testWidgets('Jogos da Organização: um seletor com turnos e eliminatórias', (tester) async {
    await abrirApp(
      tester,
      inicio: '/organizacao/jogos',
      sessao: _org,
      organizacao: {'org1'},
      dados: _real(),
    );
    expect(find.text('Rodada 1'), findsOneWidget);
    await tester.tap(find.byKey(const Key('seletor-fase')));
    await tester.pumpAndSettle();
    for (final t in ['Eliminatórias T1', '2º Turno', 'Eliminatórias T2']) {
      expect(find.text(t), findsOneWidget);
    }
    await tester.tap(find.text('Eliminatórias T1'));
    await tester.pumpAndSettle();
    expect(find.text('Rodada 1'), findsNothing);
    await tester.scrollUntilVisible(find.text('Eliminatórias do 1º turno · datas reservadas'), 200);
    expect(find.text('Eliminatórias do 1º turno · datas reservadas'), findsOneWidget);
  });

  testWidgets('Organização sorteia e gera o 1º turno', (tester) async {
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos',
      sessao: _org,
      organizacao: {'org1'},
    );
    expect(find.text('Calendário ainda não gerado'), findsOneWidget);
    await acionar(tester, 'Sortear e gerar o 1º turno');
    await tester.tap(find.text('Sortear'));
    await tester.pumpAndSettle();

    final d = gestao.temporada.dados;
    expect(d.demonstracao, isFalse);
    expect(d.partidas, hasLength(45));
    // Volta ao topo: o botão de sortear ficava no fim da lista.
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Rodada 1'), findsOneWidget);
  });

  testWidgets('trocar confronto da abertura: mostra as mudanças e grava', (tester) async {
    final dados = _real();
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    final jogo = dados.partidas.first;
    final times = {for (final t in dados.times) t.id: t.nome};
    final novo = dados.times.firstWhere((t) => t.id != jogo.mandanteId && t.id != jogo.visitanteId);

    await acionar(tester, 'Trocar um confronto desta rodada');
    await tester.tap(find.text(times[jogo.visitanteId]!).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(novo.nome).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ver mudanças'));
    await tester.pumpAndSettle();
    expect(find.textContaining('trocam de tabela no 1º turno'), findsOneWidget);
    await tester.tap(find.text('Aplicar'));
    await tester.pumpAndSettle();

    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect((salvo.mandanteId, salvo.visitanteId), (jogo.mandanteId, novo.id));
    expect(find.textContaining('Confronto trocado'), findsOneWidget);
  });

  testWidgets('jogo encerrado: corrige o placar sem reabrir', (tester) async {
    final dados = _real(
      ajustar: (l) => [l.first.comSumula(const Sumula(golsMandante: 1)), ...l.skip(1)],
    );
    final jogo = dados.partidas.first;
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${jogo.id}',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    await acionar(tester, 'Editar placar e súmula');
    // A publicada continua valendo enquanto a correção não é salva.
    expect(gestao.temporada.dados.partidas.first.sumula?.golsMandante, 1);
    await tester.tap(find.byTooltip('Mais um gol').last);
    await tester.pumpAndSettle();
    await acionar(tester, 'Salvar correção');

    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect(salvo.sumula?.golsMandante, 1);
    expect(salvo.sumula?.golsVisitante, 1);
  });

  testWidgets('lançar e encerrar súmula com placar', (tester) async {
    final dados = _real();
    final jogo = dados.partidas.first;
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${jogo.id}/sumula',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    for (final botao in [
      find.byTooltip('Mais um gol').first,
      find.byTooltip('Mais um gol').first,
      find.byTooltip('Mais um gol').last,
    ]) {
      await tester.tap(botao);
      await tester.pumpAndSettle();
    }
    await acionar(tester, 'Encerrar súmula');

    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect(salvo.sumula?.golsMandante, 2);
    expect(salvo.sumula?.golsVisitante, 1);
    expect(find.text('Encerrada'), findsOneWidget);
  });

  testWidgets('súmula registra o melhor da partida', (tester) async {
    final dados = _real();
    final jogo = dados.partidas.first;
    final atleta = dados.pessoas.firstWhere(
      (p) => p.timeId == jogo.mandanteId && p.funcao == Funcao.atleta,
    );
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${jogo.id}/sumula',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    final escolher = find.text('Escolher');
    await tester.scrollUntilVisible(escolher, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(escolher);
    await tester.pumpAndSettle();
    await tester.tap(find.text(atleta.nome.toUpperCase()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirmar'));
    await tester.pumpAndSettle();
    expect(find.text('Trocar'), findsOneWidget);

    await acionar(tester, 'Encerrar súmula');
    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect(salvo.sumula?.melhorDaPartida?.pessoaId, atleta.id);
    expect(salvo.sumula?.melhorDaPartida?.timeId, jogo.mandanteId);
  });

  testWidgets('W.O. não guarda melhor da partida', (tester) async {
    final dados = _real();
    final jogo = dados.partidas.first;
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${jogo.id}/sumula',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    final sigla = dados.times.firstWhere((t) => t.id == jogo.visitanteId).sigla;
    await tester.tap(find.text('W.O.: $sigla faltou'));
    await tester.pumpAndSettle();
    expect(find.text('Melhor da partida'), findsNothing);
    await acionar(tester, 'Encerrar súmula');
    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect(salvo.sumula?.melhorDaPartida, isNull);
  });

  testWidgets('W.O. registra 6 x 0 para o time presente', (tester) async {
    final dados = _real();
    final jogo = dados.partidas.first;
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${jogo.id}/sumula',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    final sigla = dados.times.firstWhere((t) => t.id == jogo.visitanteId).sigla;
    await tester.tap(find.text('W.O.: $sigla faltou'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Vale 6 x 0'), findsOneWidget);
    await acionar(tester, 'Encerrar súmula');
    final salvo = gestao.temporada.dados.partidas.firstWhere((p) => p.id == jogo.id);
    expect(salvo.sumula?.ausenteWo, jogo.visitanteId);
  });

  testWidgets('Disciplina: cartão gera pendência e a Organização marca como quitada', (
    tester,
  ) async {
    late Partida jogo;
    final dados = _real(
      ajustar: (ps) {
        jogo = ps.first;
        final atleta = montarTemporadaExemplo().pessoas.firstWhere(
          (p) => p.timeId == jogo.mandanteId && p.funcao == Funcao.atleta,
        );
        return [
          jogo.comSumula(
            Sumula(
              golsMandante: 1,
              cartoes: [
                CartaoAplicado(
                  pessoaId: atleta.id,
                  timeId: atleta.timeId,
                  tipo: TipoCartao.amarelo,
                ),
              ],
            ),
          ),
          ...ps.skip(1),
        ];
      },
    );
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/disciplina',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
    );
    expect(find.text('Em aberto (1)'), findsOneWidget);
    expect(find.text('R\$ 30,00'), findsOneWidget);
    await acionar(tester, 'Marcar como quitada');

    expect(gestao.temporada.dados.pagamentos, hasLength(1));
    expect(find.text('Em aberto (0)'), findsOneWidget);
    expect(find.text('Quitadas (1)'), findsOneWidget);
  });
}
