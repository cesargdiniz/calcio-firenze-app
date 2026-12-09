import 'package:calcio_regras/calcio_regras.dart';

/// Resultado de pedir um confronto num jogo da fase classificatória.
///
/// Para manter o turno válido (cada time uma vez por rodada, todos contra
/// todos uma vez e os 4 dias de descanso), o app não mexe só num jogo: os
/// times envolvidos trocam de tabela no turno inteiro. Onde estava um, passa
/// a estar o outro, nos mesmos dias e horários.
class TrocaDeConfronto {
  /// Times que trocam de tabela (id → id que assume o lugar dele).
  final Map<String, String> trocas;

  /// Jogos que mudam: antes e depois (mesmo id, dia e horário).
  final List<(Partida antes, Partida depois)> mudancas;

  /// Por que a troca não pode ser feita (jogo com súmula no caminho).
  final String? impedimento;

  const TrocaDeConfronto({required this.trocas, required this.mudancas, this.impedimento});

  bool get vazia => mudancas.isEmpty;
}

Partida _com(Partida p, {required String mandante, required String visitante}) => Partida(
  id: p.id,
  turno: p.turno,
  fase: p.fase,
  rodada: p.rodada,
  mandanteId: mandante,
  visitanteId: visitante,
  inicio: p.inicio,
  local: p.local,
  sumula: p.sumula,
);

TrocaDeConfronto _aplicar(
  List<Partida> doTurno,
  Partida jogo,
  Map<String, String> sigma,
  String mandante,
) {
  String m(String t) => sigma[t] ?? t;
  final mudancas = <(Partida, Partida)>[];
  for (final p in doTurno) {
    var a = m(p.mandanteId);
    var b = m(p.visitanteId);
    // No jogo pedido, o mandante é o escolhido.
    if (p.id == jogo.id && a != mandante) (a, b) = (b, a);
    if (a != p.mandanteId || b != p.visitanteId) {
      mudancas.add((p, _com(p, mandante: a, visitante: b)));
    }
  }
  mudancas.sort((x, y) => x.$1.inicio.compareTo(y.$1.inicio));
  final travado = mudancas.where((x) => x.$1.encerrada).length;
  return TrocaDeConfronto(
    trocas: sigma,
    mudancas: mudancas,
    impedimento: travado == 0
        ? null
        : '$travado ${travado == 1 ? 'jogo' : 'jogos'} desta troca já ${travado == 1 ? 'tem' : 'têm'} '
              'súmula encerrada.',
  );
}

/// Como fazer [jogo] ser [mandante] x [visitante] trocando times de tabela no
/// turno do jogo. Entre as possibilidades, fica a que muda menos jogos.
TrocaDeConfronto trocarConfronto({
  required List<Partida> partidas,
  required Partida jogo,
  required String mandante,
  required String visitante,
}) {
  if (mandante == visitante) throw ArgumentError('Escolha dois times diferentes.');
  final doTurno = [
    for (final p in partidas)
      if (p.turno == jogo.turno && p.fase == Fase.classificatoria) p,
  ];
  final a = jogo.mandanteId;
  final b = jogo.visitanteId;
  final atuais = {a, b};
  final pedidos = {mandante, visitante};
  final opcoes = <Map<String, String>>[];
  if (atuais.containsAll(pedidos)) {
    opcoes.add(const {});
  } else if (atuais.intersection(pedidos).length == 1) {
    final sai = atuais.difference(pedidos).single;
    final entra = pedidos.difference(atuais).single;
    opcoes.add({sai: entra, entra: sai});
  } else {
    opcoes
      ..add({a: mandante, mandante: a, b: visitante, visitante: b})
      ..add({a: visitante, visitante: a, b: mandante, mandante: b});
  }
  final candidatas = [for (final s in opcoes) _aplicar(doTurno, jogo, s, mandante)];
  candidatas.sort((x, y) {
    final i = (x.impedimento == null ? 0 : 1).compareTo(y.impedimento == null ? 0 : 1);
    return i != 0 ? i : x.mudancas.length.compareTo(y.mudancas.length);
  });
  return candidatas.first;
}
