// Master 2027, 1º turno: Udinese x Benevento na sexta de abertura, mantendo
// Foggia x Inter. Usa a mesma troca do app (trocarConfronto).
//   TZ=America/Sao_Paulo dart run tool/confronto_abertura.dart entrada.json plano.json
import 'dart:convert';
import 'dart:io';

import 'package:calcio_firenze/domain/usecases/trocar_confronto.dart';
import 'package:calcio_regras/calcio_regras.dart';

void main(List<String> args) {
  final e = jsonDecode(File(args[0]).readAsStringSync()) as Map<String, dynamic>;
  final t = (e['temporadas'] as Map<String, dynamic>)['master-2027'] as Map<String, dynamic>;
  final partidas = [
    for (final p in (t['partidas'] as List).cast<Map<String, dynamic>>())
      Partida(
        id: p['id'] as String,
        turno: p['turno'] as int,
        fase: Fase.values.byName(p['fase'] as String),
        rodada: p['rodada'] as int?,
        mandanteId: p['mandanteId'] as String,
        visitanteId: p['visitanteId'] as String,
        inicio: DateTime.parse(p['inicio'] as String).toLocal(),
      ),
  ]..sort((a, b) => a.inicio.compareTo(b.inicio));
  final r1 = partidas.where((p) => p.turno == 1 && p.rodada == 1).toList();
  for (final p in r1) {
    stdout.writeln('R1 ${p.inicio} ${p.mandanteId} x ${p.visitanteId}');
  }
  final sexta = r1.where((p) => p.inicio.weekday == DateTime.friday).toList();
  bool tem(Partida p, String a, String b) => {p.mandanteId, p.visitanteId}.containsAll([a, b]);
  if (sexta.any((p) => tem(p, 'UDI', 'BEN'))) {
    stdout.writeln('JA ESTA: Udinese x Benevento já é na sexta.');
    File(args[1]).writeAsStringSync('[]');
    return;
  }
  final jogo = sexta.firstWhere((p) => !tem(p, 'FOG', 'INT'));
  final troca = trocarConfronto(partidas: partidas, jogo: jogo, mandante: 'UDI', visitante: 'BEN');
  stdout.writeln('JOGO ${jogo.inicio} ${jogo.mandanteId} x ${jogo.visitanteId}');
  stdout.writeln('TROCAS ${troca.trocas}');
  stdout.writeln('IMPEDIMENTO ${troca.impedimento}');
  for (final (a, d) in troca.mudancas) {
    stdout.writeln('MUDA R${a.rodada} ${a.inicio} ${a.mandanteId} x ${a.visitanteId} -> ${d.mandanteId} x ${d.visitanteId}');
  }
  File(args[1]).writeAsStringSync(jsonEncode([
    for (final (_, d) in troca.mudancas) {'id': d.id, 'mandanteId': d.mandanteId, 'visitanteId': d.visitanteId},
  ]));
}
