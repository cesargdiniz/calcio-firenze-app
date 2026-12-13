import 'package:calcio_regras/calcio_regras.dart' show Partida;

import '../entities/temporada.dart';
import 'montar_painel.dart';
import 'montar_situacao.dart';

/// Resumo do próximo jogo para o cartão que aparece na resposta do Dewson.
class CartaoProximoJogo {
  final Time mandante;
  final Time visitante;
  final String quando;
  final String? local;
  final String adversario;
  final String posicaoAdversario;
  final int suspensosAdversario;
  final int penduradosAdversario;
  final String partidaId;

  const CartaoProximoJogo({
    required this.mandante,
    required this.visitante,
    required this.quando,
    required this.local,
    required this.adversario,
    required this.posicaoAdversario,
    required this.suspensosAdversario,
    required this.penduradosAdversario,
    required this.partidaId,
  });
}

class ResultadoFerramenta {
  /// Vai para a IA. Só dados públicos do campeonato.
  final Map<String, Object?> dados;

  /// Cartão para mostrar junto da resposta, quando houver.
  final CartaoProximoJogo? cartao;
  const ResultadoFerramenta(this.dados, {this.cartao});
}

/// Executa no app as ferramentas que o Dewson pede, com os mesmos cálculos
/// das telas. Só leitura; nunca devolve telefone, e-mail ou valores.
class FerramentasDewson {
  final Painel painel;

  /// Situação de quem pergunta, se for um participante com vínculo.
  final SituacaoPessoa? eu;

  const FerramentasDewson(this.painel, {this.eu});

  static const _dias = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];

  static String quando(DateTime d) {
    String dois(int n) => n.toString().padLeft(2, '0');
    return '${_dias[d.weekday - 1]} ${dois(d.day)}/${dois(d.month)} · ${dois(d.hour)}:${dois(d.minute)}';
  }

  static String _normal(String s) {
    const de = 'áàâãäéèêëíìîïóòôõöúùûüçñ';
    const para = 'aaaaaeeeeiiiiooooouuuucn';
    final b = StringBuffer();
    for (final c in s.toLowerCase().trim().split('')) {
      final i = de.indexOf(c);
      b.write(i >= 0 ? para[i] : c);
    }
    return b.toString();
  }

  Time? _time(Object? nome) {
    if (nome is! String || nome.trim().isEmpty) return null;
    final n = _normal(nome);
    final times = painel.times.values;
    return times.where((t) => _normal(t.nome) == n || _normal(t.sigla) == n).firstOrNull ??
        times.where((t) => _normal(t.nome).contains(n) || n.contains(_normal(t.nome))).firstOrNull;
  }

  Pessoa? _pessoa(Object? nome) {
    if (nome is! String || nome.trim().isEmpty) return null;
    final n = _normal(nome);
    final ativas = painel.pessoas.where((p) => p.saiuEm == null);
    return ativas.where((p) => _normal(p.nome) == n).firstOrNull ??
        ativas.where((p) => _normal(p.nome).contains(n)).firstOrNull;
  }

  String _nomeTime(String id) => painel.times[id]?.nome ?? id;
  String _nomePessoa(String id) => painel.nomes[id] ?? painel.pessoas.where((p) => p.id == id).firstOrNull?.nome ?? '—';

  Map<String, Object?> _jogo(Partida p) => {
    'mandante': _nomeTime(p.mandanteId),
    'visitante': _nomeTime(p.visitanteId),
    if (p.rodada != null) 'rodada': p.rodada,
    'quando': quando(p.inicio),
    if (p.local != null) 'local': p.local,
    if (p.sumula != null) 'placar': '${p.sumula!.golsMandante} x ${p.sumula!.golsVisitante}',
  };

  static Map<String, Object?> _naoAchei(String o) => {'erro': 'Não encontrei $o no Calcio Firenze.'};

  ResultadoFerramenta executar(String nome, Map<String, Object?> args) => switch (nome) {
    'tabela_classificacao' => ResultadoFerramenta(_tabela()),
    'jogos' => ResultadoFerramenta(_jogos(args['tipo'], args['time'])),
    'proximo_adversario' => _proximoAdversario(args['time']),
    'artilharia' => ResultadoFerramenta(_artilharia()),
    'suspensos_e_pendurados' => ResultadoFerramenta(_suspensos(args['time'])),
    'situacao_do_jogador' => ResultadoFerramenta(_jogador(args['nome'])),
    'elenco' => ResultadoFerramenta(_elenco(args['time'])),
    'destaques_do_time' => ResultadoFerramenta(_destaques(args['time'])),
    _ => const ResultadoFerramenta({'erro': 'Ferramenta desconhecida.'}),
  };

  Map<String, Object?> _tabela() => {
    'categoria': painel.categoria.nome,
    'linhas': [
      for (final l in painel.tabela)
        {
          'posicao': l.posicao,
          'time': _nomeTime(l.timeId),
          'pontos': l.pontos,
          'jogos': l.jogos,
          'vitorias': l.vitorias,
          'empates': l.empates,
          'derrotas': l.derrotas,
          'gols_pro': l.golsPro,
          'gols_contra': l.golsContra,
          'saldo': l.saldo,
        },
    ],
  };

  Map<String, Object?> _jogos(Object? tipo, Object? nomeTime) {
    final time = _time(nomeTime);
    if (nomeTime is String && nomeTime.isNotEmpty && time == null) return _naoAchei('o time "$nomeTime"');
    bool doTime(Partida p) => time == null || p.mandanteId == time.id || p.visitanteId == time.id;
    final lista = switch (tipo) {
      'resultados' => (painel.partidas.where((p) => p.encerrada && doTime(p)).toList()
            ..sort((a, b) => b.inicio.compareTo(a.inicio)))
          .take(10),
      'ao_vivo' => const <Partida>[],
      _ => painel.proximosJogos.where(doTime).take(10),
    };
    return {
      'tipo': tipo ?? 'proximos',
      if (tipo == 'ao_vivo') 'aviso': 'Jogos ao vivo aparecem com o selo AO VIVO na aba Jogos do app.',
      'jogos': [for (final p in lista) _jogo(p)],
    };
  }

  ResultadoFerramenta _proximoAdversario(Object? nomeTime) {
    final time = _time(nomeTime) ?? (nomeTime == null && eu != null ? eu!.time : null);
    if (time == null) return ResultadoFerramenta(_naoAchei('o time "${nomeTime ?? ''}"'));
    final p = painel.proximosJogos.where((p) => p.mandanteId == time.id || p.visitanteId == time.id).firstOrNull;
    if (p == null) return ResultadoFerramenta({'time': time.nome, 'aviso': 'Sem próximo jogo marcado.'});
    final advId = p.mandanteId == time.id ? p.visitanteId : p.mandanteId;
    final linha = painel.tabela.where((l) => l.timeId == advId).firstOrNull;
    final suspensos = painel.suspensos.where((s) => s.time.id == advId).toList();
    final pendurados = painel.pendurados.where((s) => s.time.id == advId).toList();
    final posicao = linha == null ? '—' : '${linha.posicao}º · ${linha.pontos} ${linha.pontos == 1 ? 'pt' : 'pts'}';
    return ResultadoFerramenta(
      {
        'time': time.nome,
        'jogo': _jogo(p),
        'adversario': _nomeTime(advId),
        'posicao_adversario': posicao,
        'suspensos_adversario': [for (final s in suspensos) s.pessoa.nome],
        'pendurados_adversario': [for (final s in pendurados) s.pessoa.nome],
      },
      cartao: CartaoProximoJogo(
        mandante: painel.time(p.mandanteId),
        visitante: painel.time(p.visitanteId),
        quando: '${p.rodada != null ? 'Rodada ${p.rodada} · ' : ''}${quando(p.inicio)}',
        local: p.local,
        adversario: _nomeTime(advId),
        posicaoAdversario: posicao,
        suspensosAdversario: suspensos.length,
        penduradosAdversario: pendurados.length,
        partidaId: p.id,
      ),
    );
  }

  Map<String, Object?> _artilharia() => {
    'artilheiros': [
      for (final a in painel.artilharia.take(10))
        {'posicao': a.posicao, 'nome': _nomePessoa(a.pessoaId), 'time': _nomeTime(a.timeId), 'gols': a.gols},
    ],
  };

  Map<String, Object?> _suspensos(Object? nomeTime) {
    final time = _time(nomeTime);
    if (nomeTime is String && nomeTime.isNotEmpty && time == null) return _naoAchei('o time "$nomeTime"');
    bool doTime(Time t) => time == null || t.id == time.id;
    return {
      'suspensos': [
        for (final s in painel.suspensos.where((s) => doTime(s.time)))
          {'nome': s.pessoa.nome, 'time': s.time.nome, 'motivo': s.motivo, if (s.retorno != null) 'retorno': s.retorno},
      ],
      'pendurados': [
        for (final s in painel.pendurados.where((s) => doTime(s.time)))
          {'nome': s.pessoa.nome, 'time': s.time.nome, 'amarelos': s.amarelos},
      ],
    };
  }

  Map<String, Object?> _jogador(Object? nome) {
    final semNome = nome == null || (nome is String && nome.trim().isEmpty);
    if (semNome && eu != null) {
      final s = eu!;
      return {
        'nome': s.pessoa.nome,
        'time': s.time.nome,
        'amarelos_no_ciclo': s.amarelosNoCiclo,
        'pendurado': s.pendurado,
        'suspenso': s.suspenso,
        if (s.motivoSuspensao != null) 'motivo_suspensao': s.motivoSuspensao,
        'impedido_por_pendencia': s.impedido,
        'pendencias_em_aberto': s.emAberto.length,
        ..._numerosDe(s.pessoa.id),
      };
    }
    if (semNome) return {'erro': 'Quem pergunta não tem jogador vinculado. Peça o nome do jogador.'};
    final p = _pessoa(nome);
    if (p == null) return _naoAchei('o jogador "$nome"');
    return {
      'nome': p.nome,
      'time': _nomeTime(p.timeId),
      'suspenso': painel.suspensos.any((s) => s.pessoa.id == p.id),
      'pendurado': painel.pendurados.any((s) => s.pessoa.id == p.id),
      ..._numerosDe(p.id),
    };
  }

  Map<String, Object?> _numerosDe(String pessoaId) {
    final c = painel.cartoes.where((c) => c.pessoaId == pessoaId).firstOrNull;
    final g = painel.artilharia.where((a) => a.pessoaId == pessoaId).firstOrNull;
    final m = painel.melhoresDaPartida.where((m) => m.pessoaId == pessoaId).firstOrNull;
    return {
      'amarelos_na_temporada': c?.amarelos ?? 0,
      'vermelhos_na_temporada': c?.vermelhos ?? 0,
      'gols': g?.gols ?? 0,
      'melhor_da_partida': m?.vezes ?? 0,
    };
  }

  Map<String, Object?> _elenco(Object? nomeTime) {
    final time = _time(nomeTime);
    if (time == null) return _naoAchei('o time "${nomeTime ?? ''}"');
    final pessoas = painel.pessoas.where((p) => p.timeId == time.id && p.saiuEm == null).toList()
      ..sort((a, b) => (a.numero ?? 999).compareTo(b.numero ?? 999));
    return {
      'time': time.nome,
      'jogadores': [
        for (final p in pessoas.where((p) => p.funcao.name == 'atleta'))
          {
            'nome': p.nome,
            if (p.numero != null) 'numero': p.numero,
            if (p.goleiro) 'posicao': 'Goleiro' else if (p.posicaoDeLinha != null) 'posicao': p.posicaoDeLinha!.rotulo,
          },
      ],
      'tecnico': [for (final p in pessoas.where((p) => p.funcao.name == 'tecnico')) p.nome],
    };
  }

  Map<String, Object?> _destaques(Object? nomeTime) {
    final time = _time(nomeTime);
    if (time == null) return _naoAchei('o time "${nomeTime ?? ''}"');
    final linha = painel.tabela.where((l) => l.timeId == time.id).firstOrNull;
    return {
      'time': time.nome,
      if (linha != null)
        'campanha': {
          'posicao': linha.posicao,
          'pontos': linha.pontos,
          'vitorias': linha.vitorias,
          'empates': linha.empates,
          'derrotas': linha.derrotas,
          'saldo': linha.saldo,
        },
      'artilheiros': [
        for (final a in painel.artilharia.where((a) => a.timeId == time.id).take(3))
          {'nome': _nomePessoa(a.pessoaId), 'gols': a.gols},
      ],
      'melhores_da_partida': [
        for (final m in painel.melhoresDaPartida.where((m) => m.timeId == time.id).take(3))
          {'nome': _nomePessoa(m.pessoaId), 'vezes': m.vezes},
      ],
      'cartoes': [
        for (final c in painel.cartoes.where((c) => c.timeId == time.id).take(5))
          {'nome': _nomePessoa(c.pessoaId), 'amarelos': c.amarelos, 'vermelhos': c.vermelhos},
      ],
    };
  }
}
