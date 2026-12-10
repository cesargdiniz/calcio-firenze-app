import 'package:calcio_regras/calcio_regras.dart';

/// Em que ponto está a súmula ao vivo de um jogo.
enum EtapaAoVivo {
  /// A mesa marca quem está presente.
  presenca,
  primeiroTempo,
  intervalo,
  segundoTempo,

  /// Jogo terminado: a mesa confere, envia ao árbitro e publica.
  fim;

  bool get emJogo => this == primeiroTempo || this == segundoTempo;

  /// Tempo em andamento (1 ou 2); nulo fora do jogo.
  int? get tempo => switch (this) {
    primeiroTempo => 1,
    segundoTempo => 2,
    _ => null,
  };
}

enum TipoLance {
  gol,

  /// Gol contra: a pessoa é do time que sofreu o gol.
  golContra,
  amarelo,
  vermelho,

  /// Atleta que não estava presente no início e chegou depois.
  chegada,
}

/// Um acontecimento registrado pela mesa durante o jogo.
class LanceAoVivo {
  final TipoLance tipo;

  /// Autor do gol (ou de quem fez contra), quem levou o cartão ou quem chegou.
  final String pessoaId;

  /// Time da pessoa.
  final String timeId;

  /// 1 ou 2. A chegada no intervalo conta como 2º tempo, minuto 0.
  final int tempo;

  /// Minuto do tempo (1 em diante), contado pelo cronômetro da mesa.
  final int minuto;

  const LanceAoVivo({
    required this.tipo,
    required this.pessoaId,
    required this.timeId,
    required this.tempo,
    required this.minuto,
  });

  /// "15' 1ºT"
  String get momento => "$minuto' $tempoºT";
}

/// Árbitro que assina a súmula pelo link enviado no WhatsApp.
class ArbitroSumula {
  final String nome;

  /// Só dígitos, com DDD (ex.: 81987654321).
  final String telefone;

  const ArbitroSumula({required this.nome, required this.telefone});

  /// "(81) 9••••-4321"
  String get telefoneMascarado {
    final d = telefone.replaceAll(RegExp(r'\D'), '');
    if (d.length < 10) return telefone;
    final ddd = d.substring(0, 2);
    final fim = d.substring(d.length - 4);
    return '($ddd) ${d[2]}••••-$fim';
  }
}

/// Assinatura do árbitro, guardada na súmula depois de publicada.
class AssinaturaSumula {
  final String nome;
  final String telefoneMascarado;
  final DateTime assinadaEm;

  /// Código do link, impresso no PDF para validação.
  final String codigo;

  const AssinaturaSumula({
    required this.nome,
    required this.telefoneMascarado,
    required this.assinadaEm,
    required this.codigo,
  });
}

/// Súmula preenchida pela mesa durante o jogo, no celular. Fica em
/// `temporadas/{t}/aoVivo/{partidaId}`; o Torcedor acompanha por ela.
class SumulaAoVivo {
  final String partidaId;
  final String mandanteId;
  final String visitanteId;
  final EtapaAoVivo etapa;

  /// Presentes no início do jogo (as chegadas ficam nos [lances]).
  final Set<String> presentes;
  final List<LanceAoVivo> lances;
  final DateTime? inicio1;
  final DateTime? fim1;
  final DateTime? inicio2;
  final DateTime? fim2;
  final MelhorDaPartida? melhor;
  final ArbitroSumula? arbitro;

  /// Código do link de assinatura enviado ao árbitro.
  final String? codigo;

  /// Observações escritas pelo árbitro ao assinar.
  final String? observacoes;
  final AssinaturaSumula? assinatura;

  /// O resultado já entrou na tabela.
  final bool publicada;

  const SumulaAoVivo({
    required this.partidaId,
    required this.mandanteId,
    required this.visitanteId,
    this.etapa = EtapaAoVivo.presenca,
    this.presentes = const {},
    this.lances = const [],
    this.inicio1,
    this.fim1,
    this.inicio2,
    this.fim2,
    this.melhor,
    this.arbitro,
    this.codigo,
    this.observacoes,
    this.assinatura,
    this.publicada = false,
  });

  factory SumulaAoVivo.nova(Partida p) =>
      SumulaAoVivo(partidaId: p.id, mandanteId: p.mandanteId, visitanteId: p.visitanteId);

  SumulaAoVivo copiar({
    EtapaAoVivo? etapa,
    Set<String>? presentes,
    List<LanceAoVivo>? lances,
    DateTime? inicio1,
    DateTime? fim1,
    DateTime? inicio2,
    DateTime? fim2,
    MelhorDaPartida? melhor,
    bool semMelhor = false,
    ArbitroSumula? arbitro,
    String? codigo,
    String? observacoes,
    AssinaturaSumula? assinatura,
    bool? publicada,
  }) => SumulaAoVivo(
    partidaId: partidaId,
    mandanteId: mandanteId,
    visitanteId: visitanteId,
    etapa: etapa ?? this.etapa,
    presentes: presentes ?? this.presentes,
    lances: lances ?? this.lances,
    inicio1: inicio1 ?? this.inicio1,
    fim1: fim1 ?? this.fim1,
    inicio2: inicio2 ?? this.inicio2,
    fim2: fim2 ?? this.fim2,
    melhor: semMelhor ? null : (melhor ?? this.melhor),
    arbitro: arbitro ?? this.arbitro,
    codigo: codigo ?? this.codigo,
    observacoes: observacoes ?? this.observacoes,
    assinatura: assinatura ?? this.assinatura,
    publicada: publicada ?? this.publicada,
  );

  String adversario(String timeId) => timeId == mandanteId ? visitanteId : mandanteId;

  /// Time que ganha o gol do lance.
  String timeDoGol(LanceAoVivo l) => l.tipo == TipoLance.golContra ? adversario(l.timeId) : l.timeId;

  Iterable<LanceAoVivo> get gols =>
      lances.where((l) => l.tipo == TipoLance.gol || l.tipo == TipoLance.golContra);

  int golsDe(String timeId) => gols.where((l) => timeDoGol(l) == timeId).length;
  int get golsMandante => golsDe(mandanteId);
  int get golsVisitante => golsDe(visitanteId);

  /// Chegada registrada para a pessoa, se houver.
  LanceAoVivo? chegadaDe(String pessoaId) => lances
      .where((l) => l.tipo == TipoLance.chegada && l.pessoaId == pessoaId)
      .firstOrNull;

  /// Quem está em campo ou no banco agora: presentes no início e chegadas.
  bool presente(String pessoaId) => presentes.contains(pessoaId) || chegadaDe(pessoaId) != null;

  /// Expulso (2º amarelo ou vermelho direto): não recebe outro cartão.
  bool expulso(String pessoaId) => cartoes.any((c) => c.pessoaId == pessoaId && c.tipo.expulsao);

  /// Cartões no formato da súmula: o segundo amarelo da mesma pessoa vira
  /// [TipoCartao.segundoAmarelo]; cartões depois da expulsão são ignorados.
  List<CartaoAplicado> get cartoes => [for (final (c, _) in cartoesComLance) c];

  /// Cartões com o lance que os gerou (para mostrar o minuto).
  List<(CartaoAplicado, LanceAoVivo)> get cartoesComLance {
    final saida = <(CartaoAplicado, LanceAoVivo)>[];
    for (final l in lances) {
      if (l.tipo != TipoLance.amarelo && l.tipo != TipoLance.vermelho) continue;
      final anteriores = saida.map((x) => x.$1).where((c) => c.pessoaId == l.pessoaId);
      if (anteriores.any((c) => c.tipo.expulsao)) continue;
      final tipo = l.tipo == TipoLance.vermelho
          ? TipoCartao.vermelho
          : anteriores.any((c) => c.tipo == TipoCartao.amarelo)
          ? TipoCartao.segundoAmarelo
          : TipoCartao.amarelo;
      saida.add((CartaoAplicado(pessoaId: l.pessoaId, timeId: l.timeId, tipo: tipo), l));
    }
    return saida;
  }

  /// Início do tempo em andamento.
  DateTime? get inicioDoTempo => switch (etapa) {
    EtapaAoVivo.primeiroTempo => inicio1,
    EtapaAoVivo.segundoTempo => inicio2,
    _ => null,
  };

  /// Tempo e minuto para um lance registrado [agora]. No intervalo, vale o
  /// início do 2º tempo.
  (int tempo, int minuto) momento(DateTime agora) {
    final inicio = inicioDoTempo;
    if (inicio == null) return (etapa == EtapaAoVivo.intervalo ? 2 : 1, 0);
    final minutos = agora.difference(inicio).inMinutes;
    return (etapa.tempo ?? 1, minutos < 0 ? 1 : minutos + 1);
  }

  /// Súmula para publicar (entra na tabela e na disciplina).
  Sumula paraSumula() => Sumula(
    golsMandante: golsMandante,
    golsVisitante: golsVisitante,
    gols: [
      for (final l in gols)
        Gol(
          timeId: timeDoGol(l),
          autorId: l.pessoaId,
          contra: l.tipo == TipoLance.golContra,
          tempo: l.tempo,
        ),
    ],
    cartoes: cartoes,
    observacoes: (observacoes ?? '').trim().isEmpty ? null : observacoes!.trim(),
    melhorDaPartida: melhor,
  );
}

/// Pedido de assinatura enviado ao árbitro. Fica em `assinaturas/{codigo}`:
/// quem tem o link lê e assina uma vez só, sem login.
class PedidoAssinatura {
  final String codigo;
  final String temporadaId;
  final String partidaId;
  final String arbitroNome;
  final String telefoneMascarado;

  /// "Udinese 4 x 2 Benevento"
  final String titulo;

  /// "CF Master 2027 · Rodada 1 · sex, 22/01 20:30"
  final String descricao;
  final List<String> gols;
  final List<String> cartoes;
  final DateTime criadoEm;
  final DateTime expiraEm;
  final DateTime? assinadaEm;
  final String? observacoes;

  const PedidoAssinatura({
    required this.codigo,
    required this.temporadaId,
    required this.partidaId,
    required this.arbitroNome,
    required this.telefoneMascarado,
    required this.titulo,
    required this.descricao,
    required this.gols,
    required this.cartoes,
    required this.criadoEm,
    required this.expiraEm,
    this.assinadaEm,
    this.observacoes,
  });

  bool get assinado => assinadaEm != null;
  bool expirado(DateTime agora) => !assinado && agora.isAfter(expiraEm);
}
