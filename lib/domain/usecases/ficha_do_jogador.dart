import 'package:calcio_regras/calcio_regras.dart';

import '../entities/temporada.dart';
import 'montar_painel.dart';

/// Números de um atleta num turno (ou na temporada).
class NumerosDoJogador {
  final int gols;
  final int golsContra;
  final int amarelos;
  final int vermelhos;
  final int melhorDaPartida;

  const NumerosDoJogador({
    this.gols = 0,
    this.golsContra = 0,
    this.amarelos = 0,
    this.vermelhos = 0,
    this.melhorDaPartida = 0,
  });

  bool get vazio => gols + golsContra + amarelos + vermelhos + melhorDaPartida == 0;

  NumerosDoJogador operator +(NumerosDoJogador o) => NumerosDoJogador(
    gols: gols + o.gols,
    golsContra: golsContra + o.golsContra,
    amarelos: amarelos + o.amarelos,
    vermelhos: vermelhos + o.vermelhos,
    melhorDaPartida: melhorDaPartida + o.melhorDaPartida,
  );
}

/// O que o atleta fez num jogo encerrado.
class LanceDoJogador {
  final Partida partida;
  final NumerosDoJogador numeros;
  const LanceDoJogador(this.partida, this.numeros);
}

/// Situação para o próximo jogo, como o Torcedor vê (sem pendências
/// financeiras).
enum SituacaoPublica { liberado, pendurado, suspenso }

/// Ficha pública de um atleta: números no turno e na temporada, situação e
/// os jogos em que marcou, levou cartão ou foi o melhor.
class FichaDoJogador {
  final Pessoa pessoa;
  final Time time;
  final Map<int, NumerosDoJogador> porTurno;
  final NumerosDoJogador temporada;
  final SituacaoPublica situacao;

  /// Suspenso: motivo e quando volta. Pendurado: quantos amarelos.
  final String? detalheSituacao;
  final List<LanceDoJogador> lances;

  const FichaDoJogador({
    required this.pessoa,
    required this.time,
    required this.porTurno,
    required this.temporada,
    required this.situacao,
    required this.detalheSituacao,
    required this.lances,
  });
}

/// Os números de [pessoaId] numa súmula.
NumerosDoJogador numerosNaSumula(Sumula s, String pessoaId) => NumerosDoJogador(
  gols: s.gols.where((g) => g.autorId == pessoaId && !g.contra).length,
  golsContra: s.gols.where((g) => g.autorId == pessoaId && g.contra).length,
  // O 2º amarelo conta como amarelo e como vermelho (como nas estatísticas).
  amarelos: s.cartoes
      .where((c) => c.pessoaId == pessoaId && c.tipo != TipoCartao.vermelho)
      .length,
  vermelhos: s.cartoes.where((c) => c.pessoaId == pessoaId && c.tipo.expulsao).length,
  melhorDaPartida: s.melhorDaPartida?.pessoaId == pessoaId ? 1 : 0,
);

/// Monta a ficha a partir do painel público. Nula se a pessoa não existe.
FichaDoJogador? fichaDoJogador(Painel painel, String pessoaId) {
  final pessoa = painel.pessoas.where((p) => p.id == pessoaId).firstOrNull;
  if (pessoa == null) return null;
  final time = painel.times[pessoa.timeId];
  if (time == null) return null;

  final porTurno = <int, NumerosDoJogador>{1: const NumerosDoJogador(), 2: const NumerosDoJogador()};
  final lances = <LanceDoJogador>[];
  for (final p in painel.partidas) {
    final s = p.sumula;
    if (s == null) continue;
    final n = numerosNaSumula(s, pessoaId);
    if (n.vazio) continue;
    lances.add(LanceDoJogador(p, n));
    // Grande final (turno 0) entra no 2º turno.
    final turno = p.turno == 1 ? 1 : 2;
    porTurno[turno] = porTurno[turno]! + n;
  }
  lances.sort((a, b) => b.partida.inicio.compareTo(a.partida.inicio));

  final suspenso = painel.suspensos.where((s) => s.pessoa.id == pessoaId).firstOrNull;
  final pendurado = painel.pendurados.where((s) => s.pessoa.id == pessoaId).firstOrNull;
  return FichaDoJogador(
    pessoa: pessoa,
    time: time,
    porTurno: porTurno,
    temporada: porTurno[1]! + porTurno[2]!,
    situacao: suspenso != null
        ? SituacaoPublica.suspenso
        : pendurado != null
        ? SituacaoPublica.pendurado
        : SituacaoPublica.liberado,
    detalheSituacao: suspenso != null
        ? [suspenso.motivo, ?suspenso.retorno].join(' · ')
        : pendurado != null
        ? '${pendurado.amarelos} ${pendurado.amarelos == 1 ? 'amarelo' : 'amarelos'}: '
              'mais um e fica fora de um jogo'
        : null,
    lances: lances,
  );
}

/// Elenco atual do time para o Torcedor: goleiro primeiro, depois por número;
/// técnico no fim. Quem saiu do time fica de fora.
List<Pessoa> elencoPublico(Painel painel, String timeId) {
  final l = [
    for (final p in painel.pessoas)
      if (p.timeId == timeId && p.saiuEm == null) p,
  ];
  int ordem(Pessoa p) => p.funcao == Funcao.tecnico ? 2 : (p.goleiro ? 0 : 1);
  l.sort((a, b) {
    final o = ordem(a).compareTo(ordem(b));
    if (o != 0) return o;
    return (a.numero ?? 999).compareTo(b.numero ?? 999);
  });
  return l;
}
