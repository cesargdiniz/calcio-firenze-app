import 'dart:typed_data';

import 'package:calcio_regras/calcio_regras.dart';

import 'categoria.dart';

/// Clube da temporada (cadastrado em "Times da temporada").
class Time {
  final String id;
  final String nome;
  final String sigla;

  /// Cor do time em ARGB (0xFFRRGGBB). Fica como int para o domínio não
  /// depender do Flutter.
  final int cor;
  final String? escudoUrl;

  /// Imagem do escudo (PNG já reduzido), enviada em "Editar time". Fica no
  /// próprio cadastro do time; sem ela, o app mostra a cor com a sigla.
  final Uint8List? escudo;

  const Time({
    required this.id,
    required this.nome,
    required this.sigla,
    required this.cor,
    this.escudoUrl,
    this.escudo,
  });
}

/// Posição em campo, informada pela Organização em Times da temporada.
enum Posicao {
  goleiro('Goleiro'),
  zagueiro('Zagueiro'),
  lateral('Lateral'),
  meioCampo('Meio-campo'),
  atacante('Atacante');

  final String rotulo;
  const Posicao(this.rotulo);
}

/// Atleta, técnico ou dirigente inscrito num elenco.
class Pessoa {
  final String id;
  final String nome;
  final String timeId;
  final Funcao funcao;
  final int? numero;
  final bool goleiro;

  /// Posição do jogador de linha (zagueiro, lateral, meio-campo ou atacante).
  /// Nula quando não informada; o goleiro é marcado por [goleiro].
  final Posicao? posicaoDeLinha;

  /// Dirigente do time na temporada (pode também ser atleta).
  final bool dirigente;

  /// Data em que deixou o elenco (demissão, desligamento, lesão ou troca de
  /// goleiro). Nula enquanto faz parte dele.
  final DateTime? saiuEm;

  const Pessoa({
    required this.id,
    required this.nome,
    required this.timeId,
    this.funcao = Funcao.atleta,
    this.numero,
    this.goleiro = false,
    this.posicaoDeLinha,
    this.dirigente = false,
    this.saiuEm,
  });

  /// Posição para mostrar: Goleiro, a posição de linha informada, ou nula.
  Posicao? get posicao => goleiro ? Posicao.goleiro : posicaoDeLinha;

  /// Cópia marcada (ou não) como dirigente do time.
  Pessoa comDirigente(bool sim) => Pessoa(
    id: id,
    nome: nome,
    timeId: timeId,
    funcao: funcao,
    numero: numero,
    goleiro: goleiro,
    posicaoDeLinha: posicaoDeLinha,
    dirigente: sim,
    saiuEm: saiuEm,
  );

  /// Cópia com nome, número e posição trocados (edição pela Organização).
  Pessoa comDados({required String nome, required int? numero, required Posicao? posicao}) =>
      Pessoa(
        id: id,
        nome: nome,
        timeId: timeId,
        funcao: funcao,
        numero: numero,
        goleiro: posicao == Posicao.goleiro,
        posicaoDeLinha: posicao == Posicao.goleiro ? null : posicao,
        dirigente: dirigente,
        saiuEm: saiuEm,
      );

  bool get ativo => saiuEm == null;

  /// Fazia parte do elenco na data? (Súmulas de jogos anteriores à saída
  /// ainda podem citar a pessoa.)
  bool noElencoEm(DateTime quando) => saiuEm == null || quando.isBefore(saiuEm!);

  /// Cópia com a saída registrada, ou desfeita quando [quando] é nulo.
  Pessoa comSaida(DateTime? quando) => Pessoa(
    id: id,
    nome: nome,
    timeId: timeId,
    funcao: funcao,
    numero: numero,
    goleiro: goleiro,
    posicaoDeLinha: posicaoDeLinha,
    dirigente: dirigente,
    saiuEm: quando,
  );

  /// A mesma pessoa em outro time (troca entre times, art. 81).
  Pessoa comTimeENumero(String novoTime, int? novoNumero) => Pessoa(
    id: id,
    nome: nome,
    timeId: novoTime,
    funcao: funcao,
    numero: novoNumero,
    goleiro: goleiro,
    posicaoDeLinha: posicaoDeLinha,
    dirigente: dirigente,
    saiuEm: saiuEm,
  );
}

/// Saídas de elenco previstas no regulamento (arts. 82 a 83.2).
enum TipoMovimentacao {
  /// Art. 81: um atleta de um time por um de outro, até 24 h depois do
  /// Draft-1. Os dois trocam de elenco; ninguém sai do campeonato.
  trocaEntreTimes('Troca entre times'),

  /// Art. 82: rescisão pedida pelo atleta; ele vai para o Draft 2.
  demissao('Demissão'),

  /// Art. 83.2: o atleta deixa o Calcio e não retorna no 2º turno.
  desligamento('Desligamento'),

  /// Registros antigos: lesão incapacitante. Hoje é um desligamento com
  /// motivo "lesão" (art. 83.2); não aparece mais como opção.
  lesao('Lesão'),

  /// Arts. 83 e 83.1: o goleiro sai e outro entra no lugar.
  trocaGoleiro('Troca de goleiro');

  final String rotulo;
  const TipoMovimentacao(this.rotulo);
}

/// Por que o atleta de linha foi desligado (só para registro: o efeito é o
/// mesmo, art. 83.2).
enum MotivoDesligamento {
  pedido('Pedido do atleta'),
  lesao('Lesão incapacitante');

  final String rotulo;
  const MotivoDesligamento(this.rotulo);
}

/// Motivos que permitem trocar o goleiro (art. 83).
enum MotivoTroca {
  lesao('Lesão incapacitante'),
  mudanca('Mudança de município');

  final String rotulo;
  const MotivoTroca(this.rotulo);
}

/// Registro de uma saída de elenco feito pela Organização.
class Movimentacao {
  final String id;
  final TipoMovimentacao tipo;
  final String pessoaId;
  final String timeId;

  /// Nome de quem saiu, guardado para o registro continuar legível mesmo
  /// depois de o elenco ser reimportado.
  final String nome;
  final DateTime data;

  /// Exame ou laudo apresentado à Organização (lesão).
  final bool laudo;

  /// Só na troca de goleiro.
  final MotivoTroca? motivoTroca;

  /// Só no desligamento.
  final MotivoDesligamento? motivoDesligamento;
  /// Na troca de goleiro, o novo goleiro; na troca entre times, o atleta
  /// que veio do outro time.
  final String? substitutoId;
  final String? substitutoNome;
  final String? observacoes;

  /// Só na troca entre times: o time de onde veio o outro atleta e os números
  /// de camisa antes da troca (para desfazer).
  final String? outroTimeId;
  final int? numeroAntes;
  final int? outroNumeroAntes;

  const Movimentacao({
    required this.id,
    required this.tipo,
    required this.pessoaId,
    required this.timeId,
    required this.nome,
    required this.data,
    this.laudo = false,
    this.motivoTroca,
    this.motivoDesligamento,
    this.substitutoId,
    this.substitutoNome,
    this.observacoes,
    this.outroTimeId,
    this.numeroAntes,
    this.outroNumeroAntes,
  });
}

/// Tudo o que o app precisa saber de uma temporada para calcular as telas.
class DadosTemporada {
  /// Ex.: "master-2027".
  final String id;
  final String nome;
  final String local;
  final List<Time> times;
  final List<Pessoa> pessoas;
  final List<Partida> partidas;
  final List<DecisaoDisciplinar> decisoes;
  final List<Pagamento> pagamentos;
  final List<AjustePontos> ajustes;
  /// Resultado dos sorteios do art. 42 por tabela: chave 1 e 2 para os
  /// turnos, 0 para a classificação geral.
  final Map<int, List<String>> sorteios;

  /// Valores do regulamento em vigor na temporada (pontos, reais, prazos).
  final Parametros parametros;

  /// Patrocinador que dá nome à competição na súmula ("CF Casa Assis 2027").
  final String? patrocinador;

  /// Datas do Draft-1 e do Draft-2 (escolha dos elencos) da categoria: chave
  /// 1 e 2. A Organização informa em Regulamento e parâmetros.
  final Map<int, DateTime> drafts;

  /// Verdadeiro enquanto o app mostra a temporada de exemplo (antes de a
  /// Organização importar os elencos reais).
  final bool demonstracao;

  /// Relógio fixo da temporada de exemplo; nulo = hora atual.
  final DateTime? relogio;

  const DadosTemporada({
    required this.id,
    required this.nome,
    required this.local,
    required this.times,
    required this.pessoas,
    required this.partidas,
    this.decisoes = const [],
    this.pagamentos = const [],
    this.ajustes = const [],
    this.sorteios = const {},
    this.parametros = Parametros.master2027,
    this.patrocinador,
    this.drafts = const {},
    this.demonstracao = false,
    this.relogio,
  });

  /// Ordem sorteada para a tabela do turno (0: classificação geral).
  List<String> ordemSorteio(int turno) => sorteios[turno] ?? const [];

  /// Categoria desta temporada (Master se o id não for conhecido).
  Categoria get categoria => Categoria.deTemporada(id) ?? Categoria.master;
}
