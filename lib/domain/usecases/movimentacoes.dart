import 'package:calcio_regras/calcio_regras.dart';

import '../entities/temporada.dart';

/// O substituto da troca de goleiro já aparece em súmula ou decisão, então a
/// movimentação não pode mais ser desfeita.
class MovimentacaoEmUso implements Exception {
  const MovimentacaoEmUso();
}

/// Por que a pessoa não pode ter esta movimentação registrada; nulo se pode.
String? impedimentoMovimentacao(TipoMovimentacao tipo, Pessoa pessoa) {
  if (!pessoa.ativo) return 'Já está fora do elenco.';
  if (pessoa.funcao != Funcao.atleta) return 'Só atletas têm movimentação registrada.';
  return switch (tipo) {
    TipoMovimentacao.demissao when pessoa.dirigente =>
      'Quem é ou foi dirigente não pode pedir demissão (art. 82).',
    TipoMovimentacao.trocaGoleiro when !pessoa.goleiro =>
      'A troca só vale para o goleiro inscrito do time (art. 83).',
    _ => null,
  };
}

/// O que o regulamento prevê para cada tipo de saída.
String consequenciaMovimentacao(TipoMovimentacao tipo) => switch (tipo) {
  TipoMovimentacao.trocaEntreTimes =>
    'Art. 81: um atleta por outro, até 24 horas depois do Draft-1, com o acordo dos dois '
        'dirigentes. Cada atleta só pode ser trocado uma vez, e goleiro só troca por goleiro. '
        'Os dois passam a jogar pelo novo time; nenhum sai do campeonato.',
  TipoMovimentacao.demissao =>
    'Art. 82: no 1º turno, o atleta vai para o Draft 2 e só volta por sorteio, nunca ao '
        'ex-clube. No 2º turno, fica fora do campeonato. Só é permitido um pedido por ano.',
  TipoMovimentacao.desligamento =>
    'Art. 83.2: vale para pedido do atleta e para lesão incapacitante (com laudo). Não há '
        'substituição automática, e quem pede desligamento não volta à competição no 2º '
        'turno. Com um atleta a menos, o time pode escolher um novo no Draft 2, na ordem do '
        'sorteio e conforme os atletas disponíveis, sem prioridade por estar em inferioridade '
        'numérica. Lesão grave depois do Draft 2: o time segue com um a menos. Goleiro: use '
        'Troca de goleiro.',
  TipoMovimentacao.lesao =>
    'Art. 83.2: não há substituição automática. Com um atleta a menos, o time pode '
        'escolher um novo no Draft 2, na ordem do sorteio e conforme os atletas disponíveis, '
        'sem prioridade por estar em inferioridade numérica. Lesão grave depois do Draft 2: '
        'o time segue com um a menos.',
  TipoMovimentacao.trocaGoleiro =>
    'Arts. 83 e 83.1: só por lesão incapacitante com laudo ou por mudança de município. '
        'O substituto precisa já ter participado de alguma categoria; goleiro externo é '
        'vedado.',
};

/// A pessoa aparece em alguma súmula (gol ou cartão) ou decisão?
bool citadoNaTemporada(DadosTemporada d, String pessoaId) =>
    d.decisoes.any((x) => x.pessoaId == pessoaId) ||
    d.partidas.any((p) {
      final s = p.sumula;
      return s != null &&
          (s.cartoes.any((c) => c.pessoaId == pessoaId) || s.gols.any((g) => g.autorId == pessoaId));
    });

/// Art. 81: as trocas valem até 24 horas depois do Draft-1. Nulo se a data
/// do Draft-1 não foi informada.
DateTime? fimDaJanelaDeTrocas(DadosTemporada d) => d.drafts[1]?.add(const Duration(hours: 24));

/// A troca já foi registrada com este atleta (cada um só pode ser trocado uma
/// vez, art. 81.1)?
bool jaTrocado(List<Movimentacao> movimentacoes, String pessoaId) => movimentacoes.any(
  (m) =>
      m.tipo == TipoMovimentacao.trocaEntreTimes &&
      (m.pessoaId == pessoaId || m.substitutoId == pessoaId),
);

/// Por que [a] e [b] não podem ser trocados; nulo se podem.
String? impedimentoTroca(List<Movimentacao> movimentacoes, Pessoa a, Pessoa b) {
  if (a.timeId == b.timeId) return 'Escolha atletas de times diferentes.';
  for (final x in [a, b]) {
    if (!x.ativo) return '${x.nome} já está fora do elenco.';
    if (x.funcao != Funcao.atleta) return 'Só atletas podem ser trocados.';
    if (jaTrocado(movimentacoes, x.id)) {
      return '${x.nome} já foi trocado; cada atleta só pode ser trocado uma vez (art. 81.1).';
    }
  }
  if (a.goleiro != b.goleiro) {
    return 'Goleiro só troca por goleiro: cada time tem exatamente 1 goleiro inscrito.';
  }
  return null;
}

/// Número de camisa do atleta no novo time: o mesmo, se estiver livre lá;
/// senão o menor livre (o goleiro tenta o 1). O dirigente pode mudar depois.
int? numeroNoNovoTime(Pessoa atleta, Iterable<Pessoa> novoElenco) {
  final usados = {
    for (final p in novoElenco)
      if (p.ativo && p.numero != null) p.numero!,
  };
  final n = atleta.numero;
  if (n != null && !usados.contains(n)) return n;
  for (var i = atleta.goleiro ? 1 : 2; i <= 99; i++) {
    if (!usados.contains(i)) return i;
  }
  return null;
}

/// Os dois atletas já no time um do outro, com o número de cada um no novo
/// elenco.
(Pessoa, Pessoa) atletasTrocados(DadosTemporada d, Pessoa a, Pessoa b) {
  Iterable<Pessoa> elenco(String timeId, String sai) =>
      d.pessoas.where((p) => p.timeId == timeId && p.id != sai);
  return (
    a.comTimeENumero(b.timeId, numeroNoNovoTime(a, elenco(b.timeId, b.id))),
    b.comTimeENumero(a.timeId, numeroNoNovoTime(b, elenco(a.timeId, a.id))),
  );
}
