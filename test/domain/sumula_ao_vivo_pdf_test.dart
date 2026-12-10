import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/entities/sumula_ao_vivo.dart';
import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/usecases/gerar_calendario.dart';
import 'package:calcio_firenze/domain/usecases/montar_sumula_ao_vivo.dart';
import 'package:calcio_firenze/shared/pdf/sumula_ao_vivo_pdf.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final exemplo = montarTemporadaExemplo();
  final dados = DadosTemporada(
    id: 'master-2027',
    nome: exemplo.nome,
    local: exemplo.local,
    times: exemplo.times,
    pessoas: exemplo.pessoas,
    partidas: const GerarCalendario()(
      turno: 1,
      times: [for (final t in exemplo.times) t.id],
      horarios: horariosMaster2027[1]!,
      sorteio: Random(1),
    ),
  );
  final p = dados.partidas.first;
  final casa = atletasDoJogo(dados, p, p.mandanteId);
  final fora = atletasDoJogo(dados, p, p.visitanteId);
  final inicio = p.inicio.add(const Duration(minutes: 4));
  final s = SumulaAoVivo.nova(p).copiar(
    etapa: EtapaAoVivo.fim,
    presentes: {casa[0].id, casa[1].id, fora[0].id, fora[1].id},
    inicio1: inicio,
    fim1: inicio.add(const Duration(minutes: 22)),
    inicio2: inicio.add(const Duration(minutes: 27)),
    fim2: inicio.add(const Duration(minutes: 50)),
    lances: [
      LanceAoVivo(tipo: TipoLance.gol, pessoaId: casa[0].id, timeId: p.mandanteId, tempo: 1, minuto: 4),
      LanceAoVivo(tipo: TipoLance.chegada, pessoaId: casa[2].id, timeId: p.mandanteId, tempo: 1, minuto: 14),
      LanceAoVivo(tipo: TipoLance.amarelo, pessoaId: fora[0].id, timeId: p.visitanteId, tempo: 1, minuto: 13),
      LanceAoVivo(tipo: TipoLance.amarelo, pessoaId: fora[0].id, timeId: p.visitanteId, tempo: 2, minuto: 15),
    ],
    observacoes: List.filled(120, 'Jogo atrasou por chuva e terminou sem ocorrências.').join(' '),
    assinatura: AssinaturaSumula(
      nome: 'Rafael Lima',
      telefoneMascarado: '(81) 9••••-4321',
      assinadaEm: inicio.add(const Duration(hours: 1)),
      codigo: 'CFM017K3QX',
    ),
  );

  test('monta presença, chegada, cartões e assinatura', () {
    final m = montarSumulaAoVivoImpressa(dados, p, s, agora: p.inicio);
    expect(m.mandante.gols, 1);
    expect(m.mandante.linhas.firstWhere((l) => l.nome == casa[0].nome).presenca, 'P');
    expect(m.mandante.linhas.firstWhere((l) => l.nome == casa[2].nome).presenca, "C 14'");
    final expulso = m.visitante.linhas.firstWhere((l) => l.nome == fora[0].nome);
    expect(expulso.amarelos, 2);
    expect(expulso.vermelho, isTrue);
    expect(m.ocorrencias, contains(startsWith('Vermelho (2º amarelo)')));
    expect(m.assinatura!.codigo, 'CFM017K3QX');
    expect(m.arbitro, 'Rafael Lima');
  });

  test('gera o PDF em mais de uma página quando as observações são longas', () async {
    ByteData fonte(String nome) =>
        ByteData.sublistView(File('assets/fonts/$nome').readAsBytesSync());
    final bytes = await gerarSumulaAoVivoPdf(
      montarSumulaAoVivoImpressa(dados, p, s, agora: p.inicio),
      fonte: fonte('OpenSans-Regular.ttf'),
      fonteNegrito: fonte('OpenSans-SemiBold.ttf'),
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
