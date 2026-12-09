import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/usecases/ficha_do_jogador.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final d = montarTemporadaExemplo();
  final painel = MontarPainel(agora: () => TemporadaExemploRepository.agora)(d, turno: Painel.geral);

  test('números de uma súmula: gol, gol contra, 2º amarelo e melhor da partida', () {
    const s = Sumula(
      golsMandante: 2,
      golsVisitante: 1,
      gols: [
        Gol(timeId: 'A', autorId: 'x'),
        Gol(timeId: 'A', autorId: 'x'),
        Gol(timeId: 'B', autorId: 'x', contra: true),
      ],
      cartoes: [
        CartaoAplicado(pessoaId: 'x', timeId: 'A', tipo: TipoCartao.amarelo),
        CartaoAplicado(pessoaId: 'x', timeId: 'A', tipo: TipoCartao.segundoAmarelo),
      ],
      melhorDaPartida: MelhorDaPartida(pessoaId: 'x', timeId: 'A'),
    );
    final n = numerosNaSumula(s, 'x');
    expect(n.gols, 2);
    expect(n.golsContra, 1);
    expect(n.amarelos, 2);
    expect(n.vermelhos, 1);
    expect(n.melhorDaPartida, 1);
    expect(numerosNaSumula(s, 'y').vazio, isTrue);
  });

  test('a ficha soma os gols da artilharia e lista os jogos', () {
    final artilheiro = artilharia(painel.partidas).first;
    final f = fichaDoJogador(painel, artilheiro.pessoaId)!;
    expect(f.temporada.gols, artilheiro.gols);
    expect(f.lances, isNotEmpty);
    expect(f.lances.fold(0, (s, l) => s + l.numeros.gols), artilheiro.gols);
    expect(f.porTurno[1]!.gols + f.porTurno[2]!.gols, artilheiro.gols);
  });

  test('suspenso aparece na ficha', () {
    if (painel.suspensos.isEmpty) return;
    final s = painel.suspensos.first;
    expect(fichaDoJogador(painel, s.pessoa.id)!.situacao, SituacaoPublica.suspenso);
  });

  test('elenco: goleiro primeiro, depois por número, técnico no fim', () {
    final e = elencoPublico(painel, 'SAM');
    expect(e, isNotEmpty);
    expect(e.first.goleiro, isTrue);
    final linha = e.where((p) => !p.goleiro && p.funcao == Funcao.atleta).toList();
    for (var i = 1; i < linha.length; i++) {
      expect(linha[i - 1].numero! <= linha[i].numero!, isTrue);
    }
    if (e.any((p) => p.funcao == Funcao.tecnico)) expect(e.last.funcao, Funcao.tecnico);
  });

  test('pessoa que não existe não tem ficha', () {
    expect(fichaDoJogador(painel, 'ninguem'), isNull);
  });
}
