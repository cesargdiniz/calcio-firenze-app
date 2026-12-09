import 'dart:math';

import 'package:calcio_firenze/domain/usecases/gerar_calendario.dart';
import 'package:calcio_firenze/domain/usecases/trocar_confronto.dart';
import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_test/flutter_test.dart';

const _times = ['UDI', 'FOG', 'COM', 'MIL', 'BEN', 'INT', 'SAM', 'FIO', 'JUV', 'SAS'];

List<Partida> _turno() => const GerarCalendario()(
  turno: 1,
  times: _times,
  horarios: horariosMaster2027[1]!,
  sorteio: Random(7),
);

List<Partida> _depois(List<Partida> antes, TrocaDeConfronto t) {
  final novos = {for (final (_, d) in t.mudancas) d.id: d};
  return [for (final p in antes) novos[p.id] ?? p];
}

void _turnoValido(List<Partida> l) {
  // Todos contra todos uma vez.
  final pares = {for (final p in l) ({p.mandanteId, p.visitanteId}.toList()..sort()).join('-')};
  expect(pares, hasLength(45));
  // Cada time uma vez por rodada.
  for (var r = 1; r <= 9; r++) {
    final times = [for (final p in l.where((p) => p.rodada == r)) ...[p.mandanteId, p.visitanteId]];
    expect(times.toSet(), hasLength(10));
  }
  // 4 dias de descanso.
  for (final t in _times) {
    final dias = [
      for (final p in l)
        if (p.mandanteId == t || p.visitanteId == t) DateTime(p.inicio.year, p.inicio.month, p.inicio.day),
    ]..sort();
    for (var i = 1; i < dias.length; i++) {
      expect(dias[i].difference(dias[i - 1]).inDays >= 4, isTrue, reason: '$t em ${dias[i]}');
    }
  }
}

void main() {
  test('abertura: um time novo no jogo troca de tabela com o que sai', () {
    final l = _turno();
    final jogo = l.firstWhere((p) => p.rodada == 1);
    final fica = jogo.mandanteId;
    final novo = _times.firstWhere((t) => t != jogo.mandanteId && t != jogo.visitanteId);
    final t = trocarConfronto(partidas: l, jogo: jogo, mandante: fica, visitante: novo);
    expect(t.impedimento, isNull);
    expect(t.trocas, {jogo.visitanteId: novo, novo: jogo.visitanteId});
    final depois = _depois(l, t);
    final j = depois.firstWhere((p) => p.id == jogo.id);
    expect((j.mandanteId, j.visitanteId), (fica, novo));
    _turnoValido(depois);
    // Os jogos que não envolvem os dois times ficam iguais.
    for (final p in l) {
      if (!{jogo.visitanteId, novo}.contains(p.mandanteId) &&
          !{jogo.visitanteId, novo}.contains(p.visitanteId)) {
        expect(depois.firstWhere((x) => x.id == p.id).mandanteId, p.mandanteId);
      }
    }
  });

  test('nenhum dos dois times estava no jogo: quatro times trocam e o turno segue válido', () {
    final l = _turno();
    final jogo = l.firstWhere((p) => p.rodada == 3);
    final outros = _times.where((t) => t != jogo.mandanteId && t != jogo.visitanteId).toList();
    final t = trocarConfronto(partidas: l, jogo: jogo, mandante: outros[0], visitante: outros[1]);
    final depois = _depois(l, t);
    final j = depois.firstWhere((p) => p.id == jogo.id);
    expect((j.mandanteId, j.visitanteId), (outros[0], outros[1]));
    _turnoValido(depois);
  });

  test('mesmos times com mando invertido muda só o jogo', () {
    final l = _turno();
    final jogo = l.first;
    final t = trocarConfronto(
      partidas: l,
      jogo: jogo,
      mandante: jogo.visitanteId,
      visitante: jogo.mandanteId,
    );
    expect(t.mudancas, hasLength(1));
  });

  test('jogo com súmula no caminho impede a troca', () {
    final l = _turno();
    final jogo = l.firstWhere((p) => p.rodada == 2);
    Partida r1De(String t) =>
        l.firstWhere((p) => p.rodada == 1 && {p.mandanteId, p.visitanteId}.contains(t));
    final novo = _times.firstWhere(
      (t) =>
          t != jogo.mandanteId &&
          t != jogo.visitanteId &&
          !{r1De(t).mandanteId, r1De(t).visitanteId}.contains(jogo.visitanteId),
    );
    final r1 = r1De(novo);
    final comSumula = [
      for (final p in l)
        p.id == r1.id
            ? Partida(
                id: p.id,
                turno: p.turno,
                fase: p.fase,
                rodada: p.rodada,
                mandanteId: p.mandanteId,
                visitanteId: p.visitanteId,
                inicio: p.inicio,
                sumula: const Sumula(golsMandante: 1),
              )
            : p,
    ];
    final t = trocarConfronto(partidas: comSumula, jogo: jogo, mandante: jogo.mandanteId, visitante: novo);
    expect(t.impedimento, isNotNull);
  });
}
