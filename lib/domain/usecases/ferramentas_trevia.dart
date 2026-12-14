import 'package:calcio_regras/calcio_regras.dart' show Fase, Partida;

import '../entities/campeoes.dart';
import '../entities/sumula_ao_vivo.dart';
import '../entities/temporada.dart';
import 'montar_painel.dart';
import 'montar_situacao.dart';

/// Resumo do próximo jogo para o cartão que aparece na resposta da Trev.ia.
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

/// Resposta que o app dá sozinho, sem IA.
class RespostaRapida {
  final String texto;
  final CartaoProximoJogo? cartao;
  const RespostaRapida(this.texto, {this.cartao});
}

class ResultadoFerramenta {
  /// Vai para a IA. Só dados públicos do campeonato.
  final Map<String, Object?> dados;

  /// Cartão para mostrar junto da resposta, quando houver.
  final CartaoProximoJogo? cartao;
  const ResultadoFerramenta(this.dados, {this.cartao});
}

/// Executa no app as ferramentas que a Trev.ia pede, com os mesmos cálculos
/// das telas. Só leitura; nunca devolve telefone, e-mail ou valores.
class FerramentasTrevia {
  final Painel painel;

  /// Situação de quem pergunta, se for um participante com vínculo.
  final SituacaoPessoa? eu;

  /// Jogos com súmula ao vivo em andamento.
  final List<SumulaAoVivo> aoVivo;

  /// Campeões das temporadas anteriores da categoria.
  final List<TituloTemporada> campeoes;

  const FerramentasTrevia(this.painel, {this.eu, this.aoVivo = const [], this.campeoes = const []});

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

  static const _fases = {
    Fase.quartas: 'Quartas de final',
    Fase.semifinal: 'Semifinal',
    Fase.finalTurno: 'Final do turno',
    Fase.grandeFinal: 'Grande final',
  };

  /// Uma linha por jogo, do jeito que a IA lê melhor.
  String _linhaJogo(Partida p) {
    final m = _nomeTime(p.mandanteId);
    final v = _nomeTime(p.visitanteId);
    final etapa = p.fase == Fase.classificatoria
        ? (p.rodada != null ? '${p.turno}º turno, rodada ${p.rodada}' : '${p.turno}º turno')
        : _fases[p.fase]!;
    final s = p.sumula;
    String placar;
    if (s == null) {
      placar = '$m x $v (a jogar)';
    } else if (s.ausenteWo != null) {
      final ausente = _nomeTime(s.ausenteWo!);
      placar = s.ausenteWo == p.mandanteId ? '$m 0 x 6 $v (W.O.: $ausente não compareceu)' : '$m 6 x 0 $v (W.O.: $ausente não compareceu)';
    } else {
      placar = '$m ${s.golsMandante} x ${s.golsVisitante} $v';
      if (s.penaltis != null) placar += ' (pênaltis ${s.penaltis!.mandante} x ${s.penaltis!.visitante})';
    }
    return '- $etapa · ${quando(p.inicio)}${p.local != null ? ' · ${p.local}' : ''} · $placar';
  }

  /// Ficha com tudo que é público e frequente: vai junto de cada pergunta,
  /// para a IA responder sem precisar chamar ferramentas. Sem telefone,
  /// e-mail, valores ou pendências financeiras.
  String resumo({String? timeDeQuemPergunta}) {
    final b = StringBuffer()
      ..writeln('CAMPEONATO: ${painel.categoria.nome} · ${painel.nomeTemporada}${painel.local.isNotEmpty ? ' · ${painel.local}' : ''}')
      ..writeln('Times: ${(painel.times.values.map((t) => t.nome).toList()..sort()).join(', ')}.');

    b
      ..writeln()
      ..writeln('TABELA (posição. time: pontos | jogos, vitórias, empates, derrotas | gols pró, gols contra, saldo)');
    for (final l in painel.tabela) {
      final sg = l.saldo > 0 ? '+${l.saldo}' : '${l.saldo}';
      b.writeln(
        '${l.posicao}. ${_nomeTime(l.timeId)}: ${l.pontos} pts | ${l.jogos}J ${l.vitorias}V ${l.empates}E ${l.derrotas}D | ${l.golsPro} GP, ${l.golsContra} GC, saldo $sg',
      );
    }

    final meu = _time(timeDeQuemPergunta);
    if (meu != null) {
      final linha = painel.tabela.where((l) => l.timeId == meu.id).firstOrNull;
      final prox = painel.proximosJogos.where((p) => p.mandanteId == meu.id || p.visitanteId == meu.id).firstOrNull;
      b
        ..writeln()
        ..writeln('TIME DE QUEM PERGUNTA: ${meu.nome}${linha != null ? ' · ${linha.posicao}º lugar, ${linha.pontos} pts' : ''}');
      if (prox == null) {
        b.writeln('Próximo jogo: nenhum marcado.');
      } else {
        final adv = prox.mandanteId == meu.id ? prox.visitanteId : prox.mandanteId;
        final la = painel.tabela.where((l) => l.timeId == adv).firstOrNull;
        b
          ..writeln('Próximo jogo:${_linhaJogo(prox).substring(1)}')
          ..writeln('Próximo adversário: ${_nomeTime(adv)}${la != null ? ' (${la.posicao}º lugar, ${la.pontos} pts)' : ''}');
      }
      if (eu != null && eu!.time.id == meu.id) {
        final s = eu!;
        b.writeln(
          'Situação de quem pergunta (${s.pessoa.nome}): ${s.amarelosNoCiclo} amarelo(s) no ciclo${s.pendurado ? ', PENDURADO' : ''}${s.suspenso ? ', SUSPENSO${s.motivoSuspensao != null ? ' (${s.motivoSuspensao})' : ''}' : ''}.',
        );
      }
    }

    if (aoVivo.isNotEmpty) {
      b
        ..writeln()
        ..writeln('AO VIVO AGORA:');
      for (final j in aoVivo) {
        b.writeln('- ${_nomeTime(j.mandanteId)} ${j.golsMandante} x ${j.golsVisitante} ${_nomeTime(j.visitanteId)}');
      }
    }

    final todos = [...painel.partidas]..sort((a, b) => a.inicio.compareTo(b.inicio));
    b
      ..writeln()
      ..writeln('TODOS OS JOGOS DA TEMPORADA (em ordem de data; "a jogar" = ainda sem súmula):');
    for (final p in todos) {
      b.writeln(_linhaJogo(p));
    }

    b
      ..writeln()
      ..writeln('SUSPENSOS PARA O PRÓXIMO JOGO:${painel.suspensos.isEmpty ? ' ninguém.' : ''}');
    for (final x in painel.suspensos) {
      b.writeln('- ${x.pessoa.nome} (${x.time.nome}): ${x.motivo}${x.retorno != null ? ' · volta ${x.retorno}' : ''}');
    }
    b.writeln('PENDURADOS (2 amarelos no ciclo):${painel.pendurados.isEmpty ? ' ninguém.' : ''}');
    for (final x in painel.pendurados) {
      b.writeln('- ${x.pessoa.nome} (${x.time.nome})');
    }

    b
      ..writeln()
      ..writeln('ELENCOS (por time: técnico, dirigente e jogadores com número e posição):');
    final porNome = painel.times.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
    for (final t in porNome) {
      final gente = painel.pessoas.where((p) => p.timeId == t.id && p.saiuEm == null).toList()
        ..sort((a, b) => (a.numero ?? 999).compareTo(b.numero ?? 999));
      String nomes(Iterable<Pessoa> l) => l.isEmpty ? 'não cadastrado' : l.map((p) => p.nome).join(', ');
      final jogadores = [
        for (final p in gente.where((p) => p.funcao.name == 'atleta'))
          '${p.numero != null ? '${p.numero} ' : ''}${p.nome}${p.goleiro ? ' (goleiro)' : p.posicaoDeLinha != null ? ' (${p.posicaoDeLinha!.rotulo.toLowerCase()})' : ''}',
      ];
      b
        ..writeln('${t.nome}:')
        ..writeln('  Técnico: ${nomes(gente.where((p) => p.funcao.name == 'tecnico'))}')
        ..writeln('  Dirigente: ${nomes(gente.where((p) => p.dirigente))}')
        ..writeln('  Jogadores (${jogadores.length}): ${jogadores.isEmpty ? 'nenhum cadastrado' : jogadores.join('; ')}');
    }

    b
      ..writeln()
      ..writeln('ARTILHARIA (gols com autor na súmula; W.O. não conta):${painel.artilharia.isEmpty ? ' ninguém marcou ainda.' : ''}');
    for (final a in painel.artilharia.take(15)) {
      b.writeln('${a.posicao}. ${_nomePessoa(a.pessoaId)} (${_nomeTime(a.timeId)}): ${a.gols} gol(s)');
    }
    return b.toString();
  }

  static const atalhoProximoAdversario = 'Quem é meu próximo adversário?';
  static const atalhoSuspensos = 'Quem está suspenso?';
  static const atalhoTabela = 'Como está a tabela?';

  /// Resposta pronta, sem IA, para as sugestões da tela. Nula quando o app não
  /// tem como responder sozinho (aí a pergunta vai para a IA).
  RespostaRapida? atalho(String pergunta, {String? timeDeQuemPergunta}) {
    switch (pergunta) {
      case atalhoProximoAdversario:
        final time = _time(timeDeQuemPergunta) ?? eu?.time;
        if (time == null) return null;
        final r = _proximoAdversario(time.nome);
        final d = r.dados;
        if (d['jogo'] == null) return RespostaRapida('O ${time.nome} não tem próximo jogo marcado ainda.');
        final jogo = d['jogo']! as Map<String, Object?>;
        final suspensos = (d['suspensos_adversario']! as List).cast<String>();
        final pendurados = (d['pendurados_adversario']! as List).cast<String>();
        final b = StringBuffer(
          'Seu próximo jogo é contra o ${d['adversario']} (${d['posicao_adversario']}), '
          '${jogo['rodada'] != null ? 'pela rodada ${jogo['rodada']}, ' : ''}${jogo['quando']}'
          '${jogo['local'] != null ? ', em ${jogo['local']}' : ''}.',
        );
        if (suspensos.isNotEmpty) b.write(' Do lado deles, ${_lista(suspensos)} ${suspensos.length == 1 ? 'está suspenso' : 'estão suspensos'}.');
        if (pendurados.isNotEmpty) b.write(' Pendurado${pendurados.length == 1 ? '' : 's'}: ${_lista(pendurados)}.');
        return RespostaRapida(b.toString(), cartao: r.cartao);
      case atalhoSuspensos:
        if (painel.suspensos.isEmpty) return const RespostaRapida('Ninguém está suspenso para o próximo jogo.');
        final b = StringBuffer('Suspensos para o próximo jogo:');
        for (final x in painel.suspensos) {
          b.write('\n• ${x.pessoa.nome} (${x.time.nome}): ${x.motivo}${x.retorno != null ? ' · volta ${x.retorno}' : ''}');
        }
        if (painel.pendurados.isNotEmpty) {
          b.write('\n\nPendurados (mais um amarelo e suspende): ${_lista([for (final p in painel.pendurados) '${p.pessoa.nome} (${p.time.nome})'])}.');
        }
        return RespostaRapida(b.toString());
      case atalhoTabela:
        if (painel.tabela.isEmpty) return null;
        final b = StringBuffer('Classificação da ${painel.categoria.nome}:');
        for (final l in painel.tabela) {
          final sg = l.saldo > 0 ? '+${l.saldo}' : '${l.saldo}';
          b.write('\n${l.posicao}. ${_nomeTime(l.timeId)}: ${l.pontos} ${l.pontos == 1 ? 'pt' : 'pts'} (${l.jogos} J, saldo $sg)');
        }
        return RespostaRapida(b.toString());
    }
    return null;
  }

  static String _lista(List<String> l) =>
      l.length <= 1 ? l.join() : '${l.sublist(0, l.length - 1).join(', ')} e ${l.last}';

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
    'melhor_ataque_e_defesa' => ResultadoFerramenta(_ataqueEDefesa()),
    'evolucao_na_tabela' => ResultadoFerramenta(_evolucao(args['time'])),
    'confronto_direto' => ResultadoFerramenta(_confronto(args['time_a'], args['time_b'])),
    'campeoes_anteriores' => ResultadoFerramenta(_campeoes()),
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
    if (tipo == 'ao_vivo') {
      return {
        'tipo': 'ao_vivo',
        'jogos': [
          for (final s in aoVivo.where((s) => time == null || s.mandanteId == time.id || s.visitanteId == time.id))
            {
              'mandante': _nomeTime(s.mandanteId),
              'visitante': _nomeTime(s.visitanteId),
              'placar': '${s.golsMandante} x ${s.golsVisitante}',
              'etapa': switch (s.etapa) {
                EtapaAoVivo.primeiroTempo => '1º tempo',
                EtapaAoVivo.intervalo => 'intervalo',
                EtapaAoVivo.segundoTempo => '2º tempo',
                _ => 'em andamento',
              },
            },
        ],
        if (aoVivo.isEmpty) 'aviso': 'Nenhum jogo ao vivo agora.',
      };
    }
    return {'tipo': tipo ?? 'proximos', 'jogos': [for (final p in lista) _jogo(p)]};
  }

  Map<String, Object?> _ataqueEDefesa() => {
    'melhor_ataque': [
      for (final g in painel.melhorAtaque.take(5))
        {'posicao': g.posicao, 'time': _nomeTime(g.timeId), 'gols_marcados': g.gols, 'jogos': g.jogos},
    ],
    'melhor_defesa': [
      for (final g in painel.melhorDefesa.take(5))
        {'posicao': g.posicao, 'time': _nomeTime(g.timeId), 'gols_sofridos': g.gols, 'jogos': g.jogos},
    ],
  };

  Map<String, Object?> _evolucao(Object? nomeTime) {
    final time = _time(nomeTime);
    if (time == null) return _naoAchei('o time "${nomeTime ?? ''}"');
    return {
      'time': time.nome,
      'turnos': [
        for (final e in painel.evolucao.entries)
          {
            'turno': e.key,
            'posicao_por_rodada': [
              for (var i = 0; i < e.value.length; i++)
                if (e.value[i][time.id] != null) {'rodada': i + 1, 'posicao': e.value[i][time.id]},
            ],
          },
      ],
    };
  }

  Map<String, Object?> _confronto(Object? a, Object? b) {
    final ta = _time(a);
    final tb = _time(b);
    if (ta == null || tb == null) return _naoAchei('um dos times');
    final jogos = painel.partidas
        .where((p) => {p.mandanteId, p.visitanteId}.containsAll({ta.id, tb.id}))
        .toList()
      ..sort((x, y) => x.inicio.compareTo(y.inicio));
    return {
      'times': [ta.nome, tb.nome],
      'temporada': painel.nomeTemporada,
      'jogos': [for (final p in jogos) _jogo(p)],
      if (jogos.isEmpty) 'aviso': 'Os dois times ainda não se enfrentaram nesta temporada.',
    };
  }

  Map<String, Object?> _campeoes() => {
    'categoria': painel.categoria.nome,
    'titulos': [
      for (final t in campeoes)
        {
          'ano': t.ano,
          'campeao': t.campeao,
          'premios': [
            for (final p in t.premios) {'premio': p.premio, 'nome': p.nome, if (p.time != null) 'time': p.time},
          ],
        },
    ],
    if (campeoes.isEmpty) 'aviso': 'Sem campeões anteriores cadastrados para esta categoria.',
  };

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
            if (p.dirigente) 'tambem_e_dirigente': true,
          },
      ],
      'tecnico': [for (final p in pessoas.where((p) => p.funcao.name == 'tecnico')) p.nome],
      'dirigente': [for (final p in pessoas.where((p) => p.dirigente)) p.nome],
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
