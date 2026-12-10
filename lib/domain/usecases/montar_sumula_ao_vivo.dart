import 'package:calcio_regras/calcio_regras.dart';

import '../entities/sumula_ao_vivo.dart';
import '../entities/temporada.dart';

String _dois(int n) => n.toString().padLeft(2, '0');
String _hora(DateTime d) => '${_dois(d.hour)}:${_dois(d.minute)}';
String _data(DateTime d) => '${_dois(d.day)}/${_dois(d.month)}/${d.year}';
const _dias = ['segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado', 'domingo'];

/// Atletas do time na data do jogo, pelo número da camisa.
List<Pessoa> atletasDoJogo(DadosTemporada d, Partida p, String timeId) =>
    d.pessoas
        .where((x) => x.timeId == timeId && x.funcao == Funcao.atleta && x.noElencoEm(p.inicio))
        .toList()
      ..sort((a, b) => (a.numero ?? 999).compareTo(b.numero ?? 999));

/// Suspensos e impedidos nesta partida: não podem ser marcados presentes.
Set<String> foraDoJogo(DadosTemporada d, Partida p, {DateTime? agora}) {
  final motor = MotorDisciplinar(
    partidas: d.partidas,
    pagamentos: d.pagamentos,
    decisoes: d.decisoes,
    agora: d.relogio ?? agora ?? DateTime.now(),
    params: d.parametros,
  );
  return {for (final s in motor.suspensosPara(p.id)) s.pessoaId, ...motor.impedidosPara(p.id)};
}

/// Textos da súmula ao vivo, usados na tela de fim, no pedido ao árbitro e no
/// PDF.
class TextosSumulaAoVivo {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;

  const TextosSumulaAoVivo(this.dados, this.partida, this.sumula);

  Pessoa? pessoa(String id) => dados.pessoas.where((x) => x.id == id).firstOrNull;
  Time? time(String id) => dados.times.where((t) => t.id == id).firstOrNull;
  String nome(String id) => pessoa(id)?.nome ?? id;
  String sigla(String id) => time(id)?.sigla ?? id;

  /// "15 Wendell" (número e nome).
  String numeroENome(String id) {
    final x = pessoa(id);
    if (x == null) return id;
    return x.numero == null ? x.nome : '${x.numero} ${x.nome}';
  }

  /// "Udinese 4 x 2 Benevento"
  String get titulo =>
      '${time(partida.mandanteId)?.nome ?? partida.mandanteId} ${sumula.golsMandante} x '
      '${sumula.golsVisitante} ${time(partida.visitanteId)?.nome ?? partida.visitanteId}';

  String get competicao => ['CF', ?dados.patrocinador, '${partida.inicio.year}'].join(' ');

  String get fase => switch (partida.fase) {
    Fase.classificatoria => '${partida.turno}º turno',
    Fase.quartas => 'Quartas · ${partida.turno}º turno',
    Fase.semifinal => 'Semifinal · ${partida.turno}º turno',
    Fase.finalTurno => 'Final · ${partida.turno}º turno',
    Fase.grandeFinal => 'Grande final',
  };

  /// "Master 2027 · Rodada 1 · sexta, 22/01/2027 20:30"
  String get descricao => [
    dados.nome,
    if (partida.rodada != null) 'Rodada ${partida.rodada}',
    '${_dias[partida.inicio.weekday - 1]}, ${_data(partida.inicio)} ${_hora(partida.inicio)}',
  ].join(' · ');

  /// "4' 1ºT 15 Wendell (UDI)" — em gol contra, "(contra)".
  List<String> get gols => [
    for (final l in sumula.gols)
      '${l.momento} ${numeroENome(l.pessoaId)} '
          '(${l.tipo == TipoLance.golContra ? 'contra, para ${sigla(sumula.timeDoGol(l))}' : sigla(l.timeId)})',
  ];

  /// Gols de um time, para o quadro de gols do PDF.
  List<String> golsDe(String timeId) => [
    for (final l in sumula.gols)
      if (sumula.timeDoGol(l) == timeId)
        '${numeroENome(l.pessoaId)}${l.tipo == TipoLance.golContra ? ' (contra)' : ''} ${l.momento}',
  ];

  /// "Amarelo: 51 Jardel Brandão (BEN) 13' 1ºT"
  List<String> get cartoes => [
    for (final (c, l) in sumula.cartoesComLance)
      '${switch (c.tipo) {
        TipoCartao.amarelo => 'Amarelo',
        TipoCartao.segundoAmarelo => 'Vermelho (2º amarelo)',
        TipoCartao.vermelho => 'Vermelho',
      }}: ${numeroENome(c.pessoaId)} (${sigla(c.timeId)}) ${l.momento}',
  ];

  /// "Chegou: 43 Zé Neto (UDI) aos 14' do 1º tempo"
  List<String> get chegadas => [
    for (final l in sumula.lances)
      if (l.tipo == TipoLance.chegada)
        l.minuto == 0
            ? 'Chegou: ${numeroENome(l.pessoaId)} (${sigla(l.timeId)}) no intervalo'
            : "Chegou: ${numeroENome(l.pessoaId)} (${sigla(l.timeId)}) aos ${l.minuto}' do ${l.tempo}º tempo",
  ];

  /// Quem foi expulso e fica suspenso no próximo jogo.
  List<String> get suspensos => [
    for (final c in sumula.cartoes)
      if (c.tipo.expulsao) nome(c.pessoaId),
  ];

  /// "20:34 – 20:56"
  static String? periodo(DateTime? inicio, DateTime? fim) =>
      inicio == null ? null : '${_hora(inicio)} – ${fim == null ? '' : _hora(fim)}';

  static String horaDe(DateTime d) => _hora(d);
  static String dataDe(DateTime d) => _data(d);
}

/// Uma linha do elenco na súmula em PDF.
class LinhaAoVivo {
  final int? numero;
  final String nome;

  /// "P" (presente), "C 14'" (chegou depois) ou vazio.
  final String presenca;
  final int amarelos;
  final bool vermelho;

  /// Suspenso ou impedido: nome riscado.
  final bool fora;

  const LinhaAoVivo({
    required this.numero,
    required this.nome,
    required this.presenca,
    this.amarelos = 0,
    this.vermelho = false,
    this.fora = false,
  });
}

class TimeAoVivoImpresso {
  final String nome;
  final int gols;
  final List<LinhaAoVivo> linhas;
  final List<String> golsTexto;
  const TimeAoVivoImpresso(this.nome, this.gols, this.linhas, this.golsTexto);
}

/// Conteúdo da súmula em PDF gerada pela súmula ao vivo.
class SumulaAoVivoImpressa {
  final String competicao;
  final String categoria;
  final String fase;
  final String? rodada;
  final String local;
  final String data;
  final String horario;
  final String? arbitro;
  final String? primeiroTempo;
  final String? segundoTempo;
  final TimeAoVivoImpresso mandante;
  final TimeAoVivoImpresso visitante;
  final List<String> ocorrencias;
  final String? melhor;
  final String? observacoes;
  final AssinaturaSumula? assinatura;
  final String nomeArquivo;

  const SumulaAoVivoImpressa({
    required this.competicao,
    required this.categoria,
    required this.fase,
    required this.rodada,
    required this.local,
    required this.data,
    required this.horario,
    required this.arbitro,
    required this.primeiroTempo,
    required this.segundoTempo,
    required this.mandante,
    required this.visitante,
    required this.ocorrencias,
    required this.melhor,
    required this.observacoes,
    required this.assinatura,
    required this.nomeArquivo,
  });
}

/// Monta a súmula em PDF a partir da súmula ao vivo.
SumulaAoVivoImpressa montarSumulaAoVivoImpressa(
  DadosTemporada d,
  Partida p,
  SumulaAoVivo s, {
  DateTime? agora,
}) {
  final t = TextosSumulaAoVivo(d, p, s);
  final fora = foraDoJogo(d, p, agora: agora);
  final cartoes = s.cartoes;

  TimeAoVivoImpresso time(String id) {
    final linhas = [
      for (final x in atletasDoJogo(d, p, id))
        LinhaAoVivo(
          numero: x.numero,
          nome: x.nome,
          presenca: s.presentes.contains(x.id)
              ? 'P'
              : switch (s.chegadaDe(x.id)) {
                  final c? => c.minuto == 0 ? 'C int.' : "C ${c.minuto}'",
                  null => '',
                },
          amarelos: cartoes
              .where((c) => c.pessoaId == x.id)
              .fold(
                0,
                (n, c) => switch (c.tipo) {
                  TipoCartao.amarelo => n + 1,
                  TipoCartao.segundoAmarelo => 2,
                  TipoCartao.vermelho => n,
                },
              ),
          vermelho: cartoes.any((c) => c.pessoaId == x.id && c.tipo.expulsao),
          fora: fora.contains(x.id),
        ),
    ];
    return TimeAoVivoImpresso(t.time(id)?.nome ?? id, s.golsDe(id), linhas, t.golsDe(id));
  }

  final m = s.melhor;
  return SumulaAoVivoImpressa(
    competicao: t.competicao,
    categoria: d.nome.replaceAll(' · ', ' '),
    fase: t.fase,
    rodada: p.rodada == null ? null : '${p.rodada}',
    local: p.local ?? d.local,
    data: '${_dias[p.inicio.weekday - 1]}, ${_data(p.inicio)}',
    horario: _hora(p.inicio),
    arbitro: s.assinatura?.nome ?? s.arbitro?.nome,
    primeiroTempo: TextosSumulaAoVivo.periodo(s.inicio1, s.fim1),
    segundoTempo: TextosSumulaAoVivo.periodo(s.inicio2, s.fim2),
    mandante: time(p.mandanteId),
    visitante: time(p.visitanteId),
    ocorrencias: [
      ...t.cartoes,
      for (final n in t.suspensos) '$n fica suspenso no próximo jogo.',
      ...t.chegadas,
    ],
    melhor: m == null ? null : '${t.numeroENome(m.pessoaId)} (${t.sigla(m.timeId)})',
    observacoes: (s.observacoes ?? '').trim().isEmpty ? null : s.observacoes!.trim(),
    assinatura: s.assinatura,
    nomeArquivo:
        'sumula-${t.sigla(p.mandanteId).toLowerCase()}-x-${t.sigla(p.visitanteId).toLowerCase()}.pdf',
  );
}
