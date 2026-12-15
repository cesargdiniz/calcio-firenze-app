import 'dart:math';

import 'package:calcio_regras/calcio_regras.dart';

import '../../domain/usecases/calendario_geral.dart';
import '../../domain/entities/categoria.dart';
import '../../domain/entities/temporada.dart';
import '../../domain/repositories/temporada_repository.dart';
import '../../domain/usecases/gerar_calendario.dart';

/// Temporada de exemplo, para ver o app funcionando antes do Firebase.
///
/// Turno 1 com as 9 rodadas no calendário e súmulas lançadas até a Rodada 3.
/// Os nomes de atletas são fictícios.
class TemporadaExemploRepository implements TemporadaRepository {
  /// "Agora" coerente com os dados: dia seguinte ao último jogo da Rodada 3.
  static final agora = DateTime(2027, 2, 26, 10);

  /// Master com resultados de exemplo; Livre e Super Master só sorteados.
  @override
  Stream<DadosCalendario> observarCalendario(String temporadaId) => observar(temporadaId).map(
    (d) => DadosCalendario(
      times: d.times,
      partidas: d.demonstracao ? const [] : d.partidas,
      drafts: d.drafts,
    ),
  );

  @override
  Stream<DadosTemporada> observar(String temporadaId) {
    final exemplo = montarTemporadaExemplo();
    if (temporadaId == exemplo.id) return Stream.value(exemplo);
    final c = Categoria.deTemporada(temporadaId) ?? Categoria.master;
    if (c != Categoria.master) return Stream.value(montarCategoriaSorteada(c));
    return Stream.value(
      DadosTemporada(
        id: temporadaId,
        nome: c.titulo,
        local: exemplo.local,
        times: const [],
        pessoas: const [],
        partidas: const [],
      ),
    );
  }
}

/// Os 10 clubes do Master 2027 (cores aproximadas das camisas; a Organização
/// ajusta cor e escudo em Gestão › Times da temporada).
const timesMaster2027 = [
  Time(id: 'INT', nome: 'Inter', sigla: 'INT', cor: 0xFF0A3D91),
  Time(id: 'FIO', nome: 'Fiorentina', sigla: 'FIO', cor: 0xFF5B2A86),
  Time(id: 'SAM', nome: 'Sampdoria', sigla: 'SAM', cor: 0xFF1B5CC1),
  Time(id: 'FOG', nome: 'Foggia', sigla: 'FOG', cor: 0xFFC8102E),
  Time(id: 'BEN', nome: 'Benevento', sigla: 'BEN', cor: 0xFFD9A400),
  Time(id: 'MIL', nome: 'Milan', sigla: 'MIL', cor: 0xFF9E1B22),
  Time(id: 'UDI', nome: 'Udinese', sigla: 'UDI', cor: 0xFF5A5A5A),
  Time(id: 'COM', nome: 'Como 1907', sigla: 'COM', cor: 0xFF2E6DB4),
  Time(id: 'JUV', nome: 'Juventus', sigla: 'JUV', cor: 0xFF111111),
  Time(id: 'SAS', nome: 'Sassuolo', sigla: 'SAS', cor: 0xFF00A752),
];

/// Atletas com papel na história de exemplo (cartões e suspensões).
const _destaques = [
  Pessoa(id: 'marcos-lima', nome: 'Marcos Lima', timeId: 'UDI', numero: 5),
  Pessoa(id: 'paulo-ribeiro', nome: 'Paulo Ribeiro', timeId: 'JUV', numero: 8),
  Pessoa(id: 'ricardo-alves', nome: 'Ricardo Alves', timeId: 'COM', numero: 6),
  Pessoa(id: 'fabio-costa', nome: 'Fábio Costa', timeId: 'MIL', numero: 4),
  Pessoa(id: 'tiago-moura', nome: 'Tiago Moura', timeId: 'BEN', numero: 10),
  Pessoa(id: 'rafael-souza', nome: 'Rafael Souza', timeId: 'SAM', numero: 7),
  Pessoa(id: 'leandro-paiva', nome: 'Leandro Paiva', timeId: 'INT', numero: 3),
  Pessoa(id: 'helio-ramos', nome: 'Hélio Ramos', timeId: 'SAM', funcao: Funcao.tecnico),
];

const _nomes = [
  'André',
  'Bruno',
  'Caio',
  'Daniel',
  'Eduardo',
  'Felipe',
  'Gustavo',
  'Henrique',
  'Igor',
  'João',
  'Lucas',
  'Mateus',
  'Nelson',
  'Otávio',
  'Pedro',
  'Renato',
  'Sérgio',
  'Thiago',
  'Vinícius',
  'Wagner',
  'Alex',
  'Diego',
  'Fernando',
  'Gilberto',
];
const _sobrenomes = [
  'Almeida',
  'Barbosa',
  'Cardoso',
  'Dias',
  'Esteves',
  'Ferreira',
  'Gomes',
  'Holanda',
  'Lacerda',
  'Martins',
  'Nogueira',
  'Oliveira',
  'Pereira',
  'Queiroz',
  'Rocha',
  'Santana',
  'Teixeira',
  'Vieira',
  'Xavier',
  'Moreira',
  'Campos',
  'Freitas',
  'Pinto',
  'Rezende',
  'Nunes',
];

/// Elencos completos: 12 atletas (o nº 1 é o goleiro), técnico e dirigente.
List<Pessoa> _elencos([List<Time> times = timesMaster2027]) {
  final pessoas = <Pessoa>[
    for (final p in _destaques)
      if (times.any((t) => t.id == p.timeId)) p,
  ];
  var k = 0;
  String proximoNome() {
    final n = '${_nomes[k % _nomes.length]} ${_sobrenomes[(k * 7 + 3) % _sobrenomes.length]}';
    k++;
    return n;
  }

  for (final t in times) {
    final ocupados = {
      for (final p in _destaques)
        if (p.timeId == t.id && p.numero != null) p.numero!,
    };
    var atletas = pessoas.where((p) => p.timeId == t.id && p.funcao == Funcao.atleta).length;
    for (var numero = 1; atletas < 12; numero++) {
      if (ocupados.contains(numero)) continue;
      pessoas.add(
        Pessoa(
          id: '${t.id.toLowerCase()}-$numero',
          nome: proximoNome(),
          timeId: t.id,
          numero: numero,
          goleiro: numero == 1,
          // O nº 9 de cada time é também o dirigente.
          dirigente: numero == 9,
        ),
      );
      atletas++;
    }
    if (!pessoas.any((p) => p.timeId == t.id && p.funcao == Funcao.tecnico)) {
      pessoas.add(
        Pessoa(
          id: '${t.id.toLowerCase()}-tecnico',
          nome: proximoNome(),
          timeId: t.id,
          funcao: Funcao.tecnico,
        ),
      );
    }
  }
  return pessoas;
}

/// Os 8 times do Livre 2027 (nomes fictícios).
const timesLivre2027 = [
  Time(id: 'FAL', nome: "Falchi d'Arno", sigla: 'FAL', cor: 0xFF1F4E79),
  Time(id: 'VOL', nome: 'Volpi Rosse', sigla: 'VOL', cor: 0xFFB3261E),
  Time(id: 'DEL', nome: 'Delfini Blu', sigla: 'DEL', cor: 0xFF1565C0),
  Time(id: 'ORS', nome: 'Orsi Bruni', sigla: 'ORS', cor: 0xFF6D4C41),
  Time(id: 'CER', nome: 'Cervi Bianchi', sigla: 'CER', cor: 0xFF78909C),
  Time(id: 'GRI', nome: 'Grifoni Verdi', sigla: 'GRI', cor: 0xFF2E7D32),
  Time(id: 'STE', nome: 'Stelle del Colle', sigla: 'STE', cor: 0xFFF9A825),
  Time(id: 'PAN', nome: 'Pantere Nere', sigla: 'PAN', cor: 0xFF212121),
];

/// Os 6 clubes do Super Master 2027, informados pela Organização em 14/12/2026
/// (dirigentes: Edy, Wellington, Enrique, Herick, Silas e Moraes). Cores
/// aproximadas; a Organização ajusta cor e escudo em Gestão › Times da temporada.
const timesSuperMaster2027 = [
  Time(id: 'FOG', nome: 'Foggia', sigla: 'FOG', cor: 0xFFC8102E),
  Time(id: 'LAZ', nome: 'Lazio', sigla: 'LAZ', cor: 0xFF5DADE2),
  Time(id: 'UDI', nome: 'Udinese', sigla: 'UDI', cor: 0xFF5A5A5A),
  Time(id: 'BOL', nome: 'Bologna', sigla: 'BOL', cor: 0xFF1A2F6B),
  Time(id: 'BEN', nome: 'Benevento', sigla: 'BEN', cor: 0xFFD9A400),
  Time(id: 'PAR', nome: 'Parma', sigla: 'PAR', cor: 0xFF1D4E89),
];

/// Times-padrão da categoria.
List<Time> timesPadrao(Categoria c) => switch (c) {
  Categoria.master => timesMaster2027,
  Categoria.livre => timesLivre2027,
  Categoria.superMaster => timesSuperMaster2027,
};

/// Livre e Super Master de demonstração: elencos fictícios e os dois turnos
/// já sorteados nas datas oficiais, ainda sem resultados. O mata-mata aparece
/// pelas datas reservadas (os confrontos saem da classificação).
DadosTemporada montarCategoriaSorteada(
  Categoria c, {
  List<Time>? times,
  Parametros? parametros,
  bool demonstracao = true,
}) {
  final lista = times ?? timesPadrao(c);
  final ids = [for (final t in lista) t.id];
  final horarios = horariosDe(c);
  // Sorteio fixo: a mesma tabela em todos os celulares.
  final rng = Random(2027 + c.index);
  return DadosTemporada(
    id: c.temporadaId,
    demonstracao: demonstracao,
    nome: c.titulo,
    local: 'Arena Gugu',
    times: lista,
    pessoas: _elencos(lista),
    partidas: [
      for (final turno in [1, 2])
        ...const GerarCalendario()(
          turno: turno,
          times: ids,
          horarios: horarios[turno]!,
          sorteio: rng,
        ),
    ],
    parametros: parametros ?? const Parametros(),
  );
}

/// Calendário pelo método do círculo: 10 times, 9 rodadas, só ida (art. 16).
List<(String, String)> _confrontos(int rodada) {
  final ids = timesMaster2027.map((t) => t.id).toList();
  final fixo = ids.first;
  final roda = ids.sublist(1);
  final r = rodada - 1;
  final girado = [...roda.sublist(r), ...roda.sublist(0, r)];
  final lista = [fixo, ...girado];
  return [
    for (var i = 0; i < 5; i++) rodada.isEven ? (lista[i], lista[9 - i]) : (lista[9 - i], lista[i]),
  ];
}

/// [demonstracao] falso trata o exemplo como temporada real (capturas de
/// tela e testes que cadastram dados).
DadosTemporada montarTemporadaExemplo({bool demonstracao = true}) {
  final partidas = <Partida>[];
  const dias = [0, 2, 3, 7, 9];
  for (var rodada = 1; rodada <= 9; rodada++) {
    final base = DateTime(2027, 1, 19, 20, 30).add(Duration(days: 14 * (rodada - 1)));
    final jogos = _confrontos(rodada);
    for (var i = 0; i < jogos.length; i++) {
      partidas.add(
        Partida(
          id: 'r$rodada-${i + 1}',
          turno: 1,
          fase: Fase.classificatoria,
          rodada: rodada,
          mandanteId: jogos[i].$1,
          visitanteId: jogos[i].$2,
          inicio: base.add(Duration(days: dias[i])),
        ),
      );
    }
  }

  // Placar determinístico para as Rodadas 1 a 3.
  var semente = 7;
  int gols() {
    semente = (semente * 1103515245 + 12345) & 0x7fffffff;
    return (semente >> 16) % 4;
  }

  final cartoes = <String, List<CartaoAplicado>>{};
  void cartao(
    int rodada,
    String pessoa,
    String time,
    TipoCartao tipo, {
    Funcao funcao = Funcao.atleta,
  }) {
    final p = partidas.firstWhere((p) => p.rodada == rodada && p.envolve(time));
    cartoes
        .putIfAbsent(p.id, () => [])
        .add(CartaoAplicado(pessoaId: pessoa, timeId: time, tipo: tipo, funcao: funcao));
  }

  cartao(1, 'paulo-ribeiro', 'JUV', TipoCartao.amarelo);
  cartao(2, 'paulo-ribeiro', 'JUV', TipoCartao.amarelo);
  cartao(3, 'paulo-ribeiro', 'JUV', TipoCartao.amarelo);
  cartao(1, 'fabio-costa', 'MIL', TipoCartao.amarelo);
  cartao(2, 'fabio-costa', 'MIL', TipoCartao.amarelo);
  cartao(2, 'tiago-moura', 'BEN', TipoCartao.amarelo);
  cartao(3, 'tiago-moura', 'BEN', TipoCartao.amarelo);
  cartao(3, 'marcos-lima', 'UDI', TipoCartao.vermelho);
  cartao(3, 'rafael-souza', 'SAM', TipoCartao.amarelo);
  cartao(3, 'leandro-paiva', 'INT', TipoCartao.amarelo);
  cartao(2, 'helio-ramos', 'SAM', TipoCartao.amarelo, funcao: Funcao.tecnico);

  // Autores dos gols: sempre entre os jogadores de linha, com alguns
  // marcando mais que os outros, para a artilharia ter um líder.
  final linha = <String, List<String>>{};
  for (final x in _elencos()) {
    if (x.funcao == Funcao.atleta && !x.goleiro) linha.putIfAbsent(x.timeId, () => []).add(x.id);
  }
  const preferencia = [0, 0, 1, 2, 0, 3, 1, 4];
  List<Gol> autores(Partida p, String timeId, int quantos, int indice) => [
    for (var k = 0; k < quantos; k++)
      Gol(
        timeId: timeId,
        autorId: linha[timeId]![preferencia[(p.rodada! * 5 + indice * 3 + k) % preferencia.length]],
        tempo: 1 + k % 2,
      ),
  ];

  for (var i = 0; i < partidas.length; i++) {
    final p = partidas[i];
    if (p.rodada! > 3) continue;
    final doMandante = gols();
    final doVisitante = gols();
    final listaGols = [
      ...autores(p, p.mandanteId, doMandante, i),
      ...autores(p, p.visitanteId, doVisitante, i + 1),
    ];
    // Melhor da partida: o primeiro a marcar pelo vencedor; no empate, o
    // primeiro a marcar no jogo; no 0 x 0, o goleiro do mandante.
    final vencedor = doMandante == doVisitante
        ? null
        : (doMandante > doVisitante ? p.mandanteId : p.visitanteId);
    final destaque =
        listaGols.where((g) => g.timeId == vencedor).firstOrNull ?? listaGols.firstOrNull;
    final goleiro = _elencos().firstWhere((x) => x.timeId == p.mandanteId && x.goleiro);
    partidas[i] = p.comSumula(
      Sumula(
        golsMandante: doMandante,
        golsVisitante: doVisitante,
        gols: listaGols,
        cartoes: cartoes[p.id] ?? const [],
        melhorDaPartida: destaque == null
            ? MelhorDaPartida(pessoaId: goleiro.id, timeId: goleiro.timeId)
            : MelhorDaPartida(pessoaId: destaque.autorId!, timeId: destaque.timeId),
      ),
    );
  }

  final jogoComoR3 = partidas.firstWhere((p) => p.rodada == 3 && p.envolve('COM'));

  return DadosTemporada(
    id: 'master-2027',
    demonstracao: demonstracao,
    relogio: TemporadaExemploRepository.agora,
    nome: 'Master · Temporada 2027',
    local: 'Arena Gugu',
    times: timesMaster2027,
    pessoas: _elencos(),
    partidas: partidas,
    decisoes: [
      DecisaoDisciplinar(
        id: 'dec-1',
        pessoaId: 'ricardo-alves',
        timeId: 'COM',
        partidaOrigemId: jogoComoR3.id,
        motivo: 'Análise de vídeo · art. 87 · grau médio',
        jogosSuspensao: 2,
      ),
    ],
  );
}
