import 'package:calcio_firenze/domain/entities/sumula_ao_vivo.dart';
import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_test/flutter_test.dart';

LanceAoVivo _l(TipoLance tipo, String pessoa, String time, {int tempo = 1, int minuto = 5}) =>
    LanceAoVivo(tipo: tipo, pessoaId: pessoa, timeId: time, tempo: tempo, minuto: minuto);

void main() {
  const base = SumulaAoVivo(partidaId: 'p1', mandanteId: 'UDI', visitanteId: 'BEN');

  test('placar conta gol contra para o adversário', () {
    final s = base.copiar(
      lances: [
        _l(TipoLance.gol, 'a', 'UDI'),
        _l(TipoLance.golContra, 'b', 'BEN'),
        _l(TipoLance.gol, 'c', 'BEN'),
      ],
    );
    expect(s.golsMandante, 2);
    expect(s.golsVisitante, 1);
    final sumula = s.paraSumula();
    expect(sumula.golsMandante, 2);
    expect(sumula.gols[1].contra, isTrue);
    expect(sumula.gols[1].timeId, 'UDI');
    expect(sumula.gols[1].autorId, 'b');
  });

  test('segundo amarelo vira expulsão e cartões depois dela são ignorados', () {
    final s = base.copiar(
      lances: [
        _l(TipoLance.amarelo, 'j', 'BEN', minuto: 13),
        _l(TipoLance.amarelo, 'j', 'BEN', tempo: 2, minuto: 15),
        _l(TipoLance.vermelho, 'j', 'BEN', tempo: 2, minuto: 16),
        _l(TipoLance.vermelho, 'x', 'UDI'),
      ],
    );
    expect(s.cartoes.map((c) => c.tipo), [
      TipoCartao.amarelo,
      TipoCartao.segundoAmarelo,
      TipoCartao.vermelho,
    ]);
    expect(s.expulso('j'), isTrue);
    expect(s.cartoesComLance[1].$2.minuto, 15);
  });

  test('chegada conta como presente', () {
    final s = base.copiar(presentes: {'a'}, lances: [_l(TipoLance.chegada, 'z', 'UDI', minuto: 14)]);
    expect(s.presente('a'), isTrue);
    expect(s.presente('z'), isTrue);
    expect(s.presente('y'), isFalse);
    expect(s.chegadaDe('z')!.momento, "14' 1ºT");
  });

  test('minuto do lance pelo início do tempo', () {
    final inicio = DateTime(2027, 1, 22, 20, 30);
    final s = base.copiar(etapa: EtapaAoVivo.segundoTempo, inicio2: inicio);
    expect(s.momento(inicio.add(const Duration(minutes: 14, seconds: 10))), (2, 15));
    expect(base.copiar(etapa: EtapaAoVivo.intervalo).momento(inicio), (2, 0));
  });

  test('telefone do árbitro aparece mascarado', () {
    const a = ArbitroSumula(nome: 'Rafael Lima', telefone: '81987654321');
    expect(a.telefoneMascarado, '(81) 9••••-4321');
  });

  test('observações vazias não entram na súmula', () {
    expect(base.copiar(observacoes: '  ').paraSumula().observacoes, isNull);
    expect(base.copiar(observacoes: ' Chuva. ').paraSumula().observacoes, 'Chuva.');
  });
}
