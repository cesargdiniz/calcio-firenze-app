import 'dart:convert';

import 'package:calcio_firenze/data/trevia/http_trevia_repository.dart';
import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/repositories/trevia_repository.dart';
import 'package:calcio_firenze/domain/usecases/ferramentas_trevia.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_firenze/modules/trevia/trevia_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Trev.ia de mentira: devolve as respostas na ordem e guarda o que recebeu.
class TreviaFalso implements TreviaRepository {
  final List<RespostaTrevia> respostas;
  final enviados = <List<Map<String, Object?>>>[];
  QuemPergunta? ultimoQuem;
  String? ultimoResumo;
  TreviaFalso(this.respostas);
  var aquecimentos = 0;

  @override
  bool get disponivel => true;

  @override
  Future<void> aquecer() async => aquecimentos++;

  @override
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
    QuemPergunta? quem,
    String? resumo,
    void Function(String textoAteAgora)? aoParcial,
  }) async {
    enviados.add([...conteudos]);
    ultimoQuem = quem;
    ultimoResumo = resumo;
    final r = respostas.removeAt(0);
    if (r is RespostaTexto && aoParcial != null && r.texto.length > 4) aoParcial(r.texto.substring(0, 4));
    return r;
  }
}

RespostaFerramentas pedir(String nome, Map<String, Object?> args) => RespostaFerramentas(
  [ChamadaFerramenta(nome, args)],
  {
    'role': 'model',
    'parts': [
      {
        'functionCall': {'name': nome, 'args': args},
      },
    ],
  },
);

void main() {
  final dados = montarTemporadaExemplo();
  final painel = MontarPainel(agora: () => TemporadaExemploRepository.agora)(dados);
  final ferramentas = FerramentasTrevia(painel);
  final primeiroJogo = painel.proximosJogos.first;
  final timeComJogo = painel.time(primeiroJogo.mandanteId).nome;

  group('Ferramentas da Trev.ia (executadas no app)', () {
    test('tabela traz todos os times com nome e pontos', () {
      final r = ferramentas.executar('tabela_classificacao', {}).dados;
      final linhas = r['linhas']! as List;
      expect(linhas, hasLength(painel.tabela.length));
      expect((linhas.first as Map)['time'], painel.time(painel.tabela.first.timeId).nome);
    });

    test('próximo adversário monta o cartão do jogo', () {
      final r = ferramentas.executar('proximo_adversario', {'time': timeComJogo.toUpperCase()});
      expect(r.cartao, isNotNull);
      expect(r.cartao!.partidaId, primeiroJogo.id);
      expect(r.dados['adversario'], painel.time(primeiroJogo.visitanteId).nome);
    });

    test('time que não existe vira erro claro, não exceção', () {
      expect(ferramentas.executar('proximo_adversario', {'time': 'Real Madrid'}).dados['erro'], contains('Não encontrei'));
      expect(ferramentas.executar('apagar_tudo', {}).dados['erro'], isNotNull);
    });

    test('nada de dado pessoal: elenco e jogador só com nome, número e posição', () {
      final elenco = jsonEncode(ferramentas.executar('elenco', {'time': timeComJogo}).dados);
      expect(elenco, isNot(contains('@')));
      expect(elenco.toLowerCase(), isNot(contains('telefone')));
      final pessoa = dados.pessoas.firstWhere((p) => p.timeId == primeiroJogo.mandanteId);
      final j = ferramentas.executar('situacao_do_jogador', {'nome': pessoa.nome}).dados;
      expect(j['nome'], pessoa.nome);
      expect(j.keys, containsAll(['gols', 'amarelos_na_temporada', 'suspenso']));
    });

    test('ataque e defesa, evolução, confronto e campeões', () {
      expect((ferramentas.executar('melhor_ataque_e_defesa', {}).dados['melhor_ataque']! as List), isNotEmpty);
      final evolucao = ferramentas.executar('evolucao_na_tabela', {'time': timeComJogo}).dados;
      expect(evolucao['time'], timeComJogo);
      final outro = painel.time(primeiroJogo.visitanteId).nome;
      final confronto = ferramentas.executar('confronto_direto', {'time_a': timeComJogo, 'time_b': outro}).dados;
      expect((confronto['jogos']! as List), isNotEmpty);
      expect(ferramentas.executar('campeoes_anteriores', {}).dados['aviso'], isNotNull);
      expect(ferramentas.executar('jogos', {'tipo': 'ao_vivo'}).dados['aviso'], 'Nenhum jogo ao vivo agora.');
    });

    test('jogador sem nome e sem vínculo pede o nome', () {
      expect(ferramentas.executar('situacao_do_jogador', {}).dados['erro'], contains('nome'));
    });
  });

  group('TreviaController', () {
    final contexto = ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel);

    test('executa a ferramenta, devolve o resultado e mostra cartão e artigo', () async {
      final repo = TreviaFalso([
        pedir('proximo_adversario', {'time': timeComJogo}),
        const RespostaTexto('Vocês jogam na próxima rodada. Atenção ao art. 69!'),
      ]);
      final c = TreviaController(repo);
      await c.perguntar('Quem é meu próximo adversário?', contexto);

      final ultima = c.state.mensagens.last;
      expect(ultima.doTrevia, isTrue);
      expect(ultima.cartao?.partidaId, primeiroJogo.id);
      expect(ultima.artigos, ['69']);
      final segunda = repo.enviados[1];
      expect(segunda.last['role'], 'user');
      expect(jsonEncode(segunda.last), contains('functionResponse'));
      expect(c.state.pensando, isFalse);
    });

    test('erro do servidor aparece e a pergunta não fica na conversa', () async {
      final repo = TreviaFalso([
        const RespostaErro('A Trev.ia está atendendo muita gente agora.'),
        const RespostaTexto('Oi!'),
      ]);
      final c = TreviaController(repo);
      await c.perguntar('Primeira', contexto);
      expect(c.state.mensagens.last.erro, isTrue);
      await c.perguntar('Segunda', contexto);
      expect(jsonEncode(repo.enviados[1]), isNot(contains('Primeira')));
    });

    test('para depois de 4 rodadas de ferramenta', () async {
      final repo = TreviaFalso([for (var i = 0; i < 5; i++) pedir('artilharia', {})]);
      final c = TreviaController(repo);
      await c.perguntar('Loop?', contexto);
      expect(repo.enviados, hasLength(5));
      expect(c.state.mensagens.last.erro, isTrue);
    });

    test('artigos citados', () {
      expect(TreviaController.artigosDe('Veja o art. 69 e o artigo 73.1.'), ['69', '73.1']);
    });
  });

  group('HttpTreviaRepository', () {
    test('sem endereço: indisponível e não chama a rede', () async {
      var chamou = false;
      final repo = HttpTreviaRepository(
        endereco: '',
        cliente: MockClient((_) async {
          chamou = true;
          return http.Response('{}', 200);
        }),
        atestado: () async => 'tok',
      );
      expect(repo.disponivel, isFalse);
      expect(await repo.enviar(temporada: 'master-2027', categoria: 'Master', perfil: 'torcedor', conteudos: const []), isA<RespostaErro>());
      expect(chamou, isFalse);
    });

    test('manda o atestado do App Check e lê texto e ferramentas', () async {
      final cabecalhos = <String?>[];
      final respostas = [
        {'tipo': 'texto', 'texto': 'Oi'},
        {
          'tipo': 'ferramentas',
          'conteudo': {
            'role': 'model',
            'parts': [
              {
                'functionCall': {
                  'name': 'jogos',
                  'args': {'tipo': 'proximos'},
                },
              },
            ],
          },
        },
      ];
      final repo = HttpTreviaRepository(
        endereco: 'https://trevia.exemplo',
        cliente: MockClient((req) async {
          cabecalhos.add(req.headers['x-firebase-appcheck']);
          return http.Response.bytes(utf8.encode(jsonEncode(respostas.removeAt(0))), 200);
        }),
        atestado: () async => 'token-app-check',
      );
      expect(await repo.enviar(temporada: 'master-2027', categoria: 'Master', perfil: 'torcedor', conteudos: const []), isA<RespostaTexto>());
      final f = await repo.enviar(temporada: 'master-2027', categoria: 'Master', perfil: 'torcedor', conteudos: const []);
      expect((f as RespostaFerramentas).chamadas.single.nome, 'jogos');
      expect(cabecalhos, ['token-app-check', 'token-app-check']);
    });

    test('com fluxo, entrega o texto aos pedaços e a resposta final', () async {
      Map<String, dynamic>? corpo;
      final repo = HttpTreviaRepository(
        endereco: 'https://trevia.exemplo',
        cliente: MockClient((req) async {
          corpo = jsonDecode(req.body) as Map<String, dynamic>;
          final linhas = [
            {'tipo': 'parcial', 'texto': 'A Udinese '},
            {'tipo': 'parcial', 'texto': 'lidera.'},
            {'tipo': 'texto', 'texto': 'A Udinese lidera.'},
          ].map(jsonEncode).join('\n');
          return http.Response.bytes(utf8.encode('$linhas\n'), 200, headers: {'content-type': 'application/x-ndjson; charset=utf-8'});
        }),
        atestado: () async => 'tok',
      );
      final parciais = <String>[];
      final r = await repo.enviar(
        temporada: 'master-2027',
        categoria: 'Master',
        perfil: 'torcedor',
        conteudos: const [],
        aoParcial: parciais.add,
      );
      expect(corpo?['fluxo'], isTrue);
      expect(parciais, ['A Udinese ', 'A Udinese lidera.']);
      expect((r as RespostaTexto).texto, 'A Udinese lidera.');
    });

    test('sem atestado: não envia e explica', () async {
      var chamou = false;
      final repo = HttpTreviaRepository(
        endereco: 'https://trevia.exemplo',
        cliente: MockClient((_) async {
          chamou = true;
          return http.Response('{}', 200);
        }),
        atestado: () async => null,
      );
      final r = await repo.enviar(temporada: 'master-2027', categoria: 'Master', perfil: 'torcedor', conteudos: const []);
      expect((r as RespostaErro).mensagem, contains('versão oficial'));
      expect(chamou, isFalse);
    });
  });

  group('quem pergunta', () {
    test('vai só o primeiro nome, o time e o papel', () {
      const q = QuemPergunta(nome: '  Cesar Gomes Diniz ', time: 'Udinese', papel: 'Dirigente');
      expect(q.toJson(), {'nome': 'Cesar', 'time': 'Udinese', 'papel': 'Dirigente'});
      expect(const QuemPergunta(nome: ' ').toJson(), isEmpty);
    });

    test('o controller manda quem pergunta ao servidor', () async {
      final falso = TreviaFalso([const RespostaTexto('Oi, Cesar!')]);
      final c = TreviaController(falso);
      await c.perguntar(
        'Quem é meu próximo adversário?',
        ContextoTrevia(
          categoria: 'Master',
          perfil: 'organizacao',
          painel: painel,
          quem: const QuemPergunta(nome: 'Cesar Diniz', time: 'Udinese'),
        ),
      );
      expect(falso.ultimoQuem?.toJson(), {'nome': 'Cesar', 'time': 'Udinese'});
      await c.close();
    });
  });

  group('ficha do campeonato', () {
    test('traz tabela, todos os jogos, cartões e artilharia, sem dados pessoais', () {
      final r = ferramentas.resumo();
      expect(r, contains('TABELA'));
      expect(r, contains('TODOS OS JOGOS DA TEMPORADA'));
      expect(r, contains('SUSPENSOS PARA O PRÓXIMO JOGO'));
      expect(r, contains('ARTILHARIA'));
      for (final l in painel.tabela) {
        expect(r, contains(painel.times[l.timeId]!.nome));
      }
      expect(r.split('\n').where((l) => l.startsWith('- ') && l.contains(' x ')).length, greaterThanOrEqualTo(painel.partidas.length));
      expect(r, isNot(contains('@')));
      expect(r.length, lessThan(60000));
    });

    test('traz o elenco de cada time com técnico e dirigente', () {
      final r = ferramentas.resumo();
      expect(r, contains('ELENCOS'));
      for (final t in painel.times.values) {
        expect(r, contains('${t.nome}:'));
      }
      expect('Dirigente:'.allMatches(r).length, painel.times.length);
      for (final p in painel.pessoas.where((p) => p.dirigente && p.saiuEm == null)) {
        expect(r, contains(p.nome));
        final e = ferramentas.executar('elenco', {'time': painel.times[p.timeId]!.nome}).dados;
        expect(e['dirigente'], contains(p.nome));
      }
    });

    test('com o time de quem pergunta, traz o próximo jogo e o adversário', () {
      final time = painel.times[painel.proximosJogos.first.mandanteId]!.nome;
      final r = ferramentas.resumo(timeDeQuemPergunta: time);
      expect(r, contains('TIME DE QUEM PERGUNTA: $time'));
      expect(r, contains('Próximo adversário:'));
    });

    test('o controller manda a ficha junto da pergunta', () async {
      final falso = TreviaFalso([const RespostaTexto('A líder é a Udinese.')]);
      final c = TreviaController(falso);
      await c.perguntar('quem lidera?', ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel));
      expect(falso.ultimoResumo, contains('TABELA'));
      await c.close();
    });
  });

  group('respostas rápidas (sem IA)', () {
    test('tabela e suspensos saem do próprio app', () {
      final t = ferramentas.atalho(FerramentasTrevia.atalhoTabela)!;
      expect(t.texto, startsWith('Classificação da'));
      expect(t.texto.split('\n').length, painel.tabela.length + 1);
      final s = ferramentas.atalho(FerramentasTrevia.atalhoSuspensos)!;
      expect(s.texto, painel.suspensos.isEmpty ? contains('Ninguém') : contains('Suspensos para o próximo jogo'));
    });

    test('próximo adversário usa o time de quem pergunta e traz o cartão', () {
      final p = painel.proximosJogos.first;
      final time = painel.times[p.mandanteId]!.nome;
      final r = ferramentas.atalho(FerramentasTrevia.atalhoProximoAdversario, timeDeQuemPergunta: time)!;
      expect(r.texto, contains('Seu próximo jogo é contra o ${painel.times[p.visitanteId]!.nome}'));
      expect(r.cartao?.partidaId, p.id);
      expect(ferramentas.atalho(FerramentasTrevia.atalhoProximoAdversario), isNull);
      expect(ferramentas.atalho('Qualquer outra coisa?'), isNull);
    });

    test('sugestão tocada não chama o servidor; pergunta digitada chama', () async {
      final falso = TreviaFalso([const RespostaTexto('Tabela pela IA.')]);
      final c = TreviaController(falso);
      final ctx = ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel);
      await c.perguntar(FerramentasTrevia.atalhoTabela, ctx, atalho: true);
      expect(falso.enviados, isEmpty);
      expect(c.state.mensagens.last.texto, startsWith('Classificação da'));
      await c.perguntar(FerramentasTrevia.atalhoTabela, ctx);
      expect(falso.enviados, hasLength(1));
      await c.close();
    });

    test('enquanto a resposta chega, a mensagem vai crescendo', () async {
      final falso = TreviaFalso([const RespostaTexto('A Udinese lidera.')]);
      final c = TreviaController(falso);
      final estados = <EstadoTrevia>[];
      final sub = c.stream.listen(estados.add);
      await c.perguntar('quem lidera?', ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel));
      await Future<void>.delayed(Duration.zero);
      final parcial = estados.firstWhere((e) => e.escrevendo);
      expect(parcial.mensagens.last.texto, 'A Ud');
      expect(estados.last.escrevendo, isFalse);
      expect(estados.last.mensagens.last.texto, 'A Udinese lidera.');
      await sub.cancel();
      await c.close();
    });
  });

  group('falhas passageiras', () {
    test('tenta de novo uma vez, sem a pessoa perceber', () async {
      final falso = TreviaFalso([
        const RespostaErro('lotado', repetir: true),
        const RespostaTexto('A Udinese lidera.'),
      ]);
      final c = TreviaController(falso);
      await c.perguntar('quem lidera?', ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel));
      expect(falso.enviados, hasLength(2));
      expect(c.state.mensagens.last.texto, 'A Udinese lidera.');
      expect(c.state.mensagens.where((m) => m.erro), isEmpty);
      await c.close();
    });

    test('não repete erro definitivo nem insiste mais de uma vez', () async {
      final falso = TreviaFalso([
        const RespostaErro('lotado', repetir: true),
        const RespostaErro('lotado de novo', repetir: true),
      ]);
      final c = TreviaController(falso);
      await c.perguntar('quem lidera?', ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel));
      expect(falso.enviados, hasLength(2));
      expect(c.state.mensagens.last.erro, isTrue);

      final definitivo = TreviaFalso([const RespostaErro('Não posso responder isso.')]);
      final c2 = TreviaController(definitivo);
      await c2.perguntar('xyz', ContextoTrevia(categoria: 'Master', perfil: 'torcedor', painel: painel));
      expect(definitivo.enviados, hasLength(1));
      await c.close();
      await c2.close();
    });

    test('aquecer chama o servidor sem IA e o HTTP marca 503 como passageiro', () async {
      final falso = TreviaFalso([]);
      TreviaController(falso).aquecer();
      await Future<void>.delayed(Duration.zero);
      expect(falso.aquecimentos, 1);

      final caminhos = <String>[];
      final repo = HttpTreviaRepository(
        endereco: 'https://trevia.exemplo',
        cliente: MockClient((req) async {
          caminhos.add(req.url.path);
          if (req.url.path == '/aquecer') return http.Response('{"ok":true}', 200);
          return http.Response.bytes(utf8.encode(jsonEncode({'tipo': 'erro', 'mensagem': 'Lotado.'})), 503);
        }),
        atestado: () async => 'tok',
      );
      await repo.aquecer();
      final r = await repo.enviar(temporada: 'master-2027', categoria: 'Master', perfil: 'torcedor', conteudos: const []);
      expect(caminhos, ['/aquecer', '/v1/conversa']);
      expect((r as RespostaErro).repetir, isTrue);
    });
  });
}
