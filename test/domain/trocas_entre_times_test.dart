import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/usecases/movimentacoes.dart';
import 'package:flutter_test/flutter_test.dart';

const _a = Pessoa(id: 'a', nome: 'Ana', timeId: 'X', numero: 10);
const _b = Pessoa(id: 'b', nome: 'Bia', timeId: 'Y', numero: 7);
const _gx = Pessoa(id: 'gx', nome: 'Gol X', timeId: 'X', numero: 1, goleiro: true);
const _y10 = Pessoa(id: 'y10', nome: 'Dez Y', timeId: 'Y', numero: 10);

void main() {
  test('pode trocar atletas de linha de times diferentes', () {
    expect(impedimentoTroca(const [], _a, _b), isNull);
  });

  test('mesmo time, goleiro por linha e atleta já trocado são barrados', () {
    expect(impedimentoTroca(const [], _a, _gx), isNotNull);
    expect(impedimentoTroca(const [], _gx, _b), contains('Goleiro só troca por goleiro'));
    final feita = Movimentacao(
      id: 'm',
      tipo: TipoMovimentacao.trocaEntreTimes,
      pessoaId: 'a',
      timeId: 'X',
      nome: 'Ana',
      data: DateTime(2026, 12, 4),
      substitutoId: 'z',
    );
    expect(impedimentoTroca([feita], _a, _b), contains('uma vez'));
  });

  test('número já usado no novo time vira o menor livre', () {
    expect(numeroNoNovoTime(_a, [_y10, _b]), 2);
    expect(numeroNoNovoTime(_b, [_a, _gx]), 7);
  });

  test('janela: 24 horas depois do Draft-1', () {
    final d = DadosTemporada(
      id: 'master-2027',
      nome: 'Master',
      local: 'Arena',
      times: const [],
      pessoas: const [],
      partidas: const [],
      drafts: {1: DateTime(2026, 12, 3, 20)},
    );
    expect(fimDaJanelaDeTrocas(d), DateTime(2026, 12, 4, 20));
  });
}
