import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/campeoes.dart';
import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/trevia_repository.dart';
import '../../domain/usecases/ferramentas_trevia.dart';
import '../../domain/usecases/montar_painel.dart';
import '../../domain/usecases/montar_situacao.dart';

/// Uma fala na conversa.
class MensagemTrevia {
  final bool doTrevia;
  final String texto;
  final CartaoProximoJogo? cartao;

  /// Artigos do regulamento citados ("69", "73.1").
  final List<String> artigos;
  final bool erro;

  const MensagemTrevia({
    required this.doTrevia,
    required this.texto,
    this.cartao,
    this.artigos = const [],
    this.erro = false,
  });
}

class EstadoTrevia {
  final List<MensagemTrevia> mensagens;
  final bool pensando;

  /// O que a Trev.ia está fazendo agora ("consultando a tabela…").
  final String? fazendo;

  /// A resposta está chegando aos pedaços (a última mensagem vai crescendo).
  final bool escrevendo;

  const EstadoTrevia({this.mensagens = const [], this.pensando = false, this.fazendo, this.escrevendo = false});
}

/// Contexto lido na hora da pergunta: categoria, perfil e dados públicos.
class ContextoTrevia {
  /// Documento da temporada (ex.: master-2027), para as Configurações da IA.
  final String temporada;
  final String categoria;
  final String perfil;
  final Painel? painel;
  final SituacaoPessoa? eu;
  final List<SumulaAoVivo> aoVivo;
  final List<TituloTemporada> campeoes;

  /// Primeiro nome, time e papel de quem pergunta (quando houver).
  final QuemPergunta? quem;
  const ContextoTrevia({
    this.quem,
    this.temporada = 'master-2027',
    required this.categoria,
    required this.perfil,
    this.painel,
    this.eu,
    this.aoVivo = const [],
    this.campeoes = const [],
  });
}

/// Conversa com a Trev.ia. Executa no app as ferramentas que a IA pede.
class TreviaController extends Cubit<EstadoTrevia> {
  final TreviaRepository _repositorio;

  /// Conversa no formato do Gemini (só as últimas falas vão ao servidor).
  final List<Map<String, Object?>> _conteudos = [];

  static const _maxRodadas = 4;
  static const _maxConteudos = 20;

  TreviaController(this._repositorio) : super(const EstadoTrevia());

  bool get disponivel => _repositorio.disponivel;

  static final _artigo = RegExp(r'art(?:igo)?s?\.?\s*(\d+(?:\.\d+)?)', caseSensitive: false);

  static List<String> artigosDe(String texto) =>
      {for (final m in _artigo.allMatches(texto)) m.group(1)!}.toList();

  static const _rotulos = {
    'tabela_classificacao': 'consultando a tabela…',
    'jogos': 'consultando os jogos…',
    'proximo_adversario': 'olhando o próximo jogo…',
    'artilharia': 'contando os gols…',
    'suspensos_e_pendurados': 'conferindo suspensões…',
    'situacao_do_jogador': 'conferindo os cartões…',
    'elenco': 'abrindo o elenco…',
    'destaques_do_time': 'buscando os destaques…',
    'melhor_ataque_e_defesa': 'comparando ataques e defesas…',
    'evolucao_na_tabela': 'revendo as rodadas…',
    'confronto_direto': 'buscando o confronto…',
    'campeoes_anteriores': 'abrindo a galeria de campeões…',
  };

  /// [atalho]: a pergunta veio de uma sugestão pronta. Se o app souber
  /// responder sozinho (próximo adversário, suspensos, tabela), responde na
  /// hora, sem IA.
  Future<void> perguntar(String texto, ContextoTrevia contexto, {bool atalho = false}) async {
    final pergunta = texto.trim();
    if (pergunta.isEmpty || state.pensando) return;
    final limitada = pergunta.length > 1000 ? pergunta.substring(0, 1000) : pergunta;
    _conteudos.add({
      'role': 'user',
      'parts': [
        {'text': limitada},
      ],
    });
    var mensagens = [...state.mensagens, MensagemTrevia(doTrevia: false, texto: limitada)];
    emit(EstadoTrevia(mensagens: mensagens, pensando: true));

    final ferramentas = contexto.painel == null
        ? null
        : FerramentasTrevia(contexto.painel!, eu: contexto.eu, aoVivo: contexto.aoVivo, campeoes: contexto.campeoes);
    if (atalho && ferramentas != null) {
      final rapida = ferramentas.atalho(limitada, timeDeQuemPergunta: contexto.quem?.time);
      if (rapida != null) {
        _conteudos.add({
          'role': 'model',
          'parts': [
            {'text': rapida.texto},
          ],
        });
        emit(
          EstadoTrevia(
            mensagens: [...mensagens, MensagemTrevia(doTrevia: true, texto: rapida.texto, cartao: rapida.cartao)],
          ),
        );
        return;
      }
    }
    final resumo = ferramentas?.resumo(timeDeQuemPergunta: contexto.quem?.time);

    CartaoProximoJogo? cartao;
    var repetiu = false;
    for (var rodada = 0; rodada <= _maxRodadas; rodada++) {
      _aparar();
      var r = await _enviarUmaVez(contexto, resumo, () => cartao, mensagens);
      if (isClosed) return;
      // Falha passageira: tenta mais uma vez, sem a pessoa perceber.
      if (r is RespostaErro && r.repetir && !repetiu) {
        repetiu = true;
        emit(EstadoTrevia(mensagens: mensagens, pensando: true, fazendo: 'tentando de novo…'));
        await Future<void>.delayed(_pausaAntesDeRepetir);
        if (isClosed) return;
        r = await _enviarUmaVez(contexto, resumo, () => cartao, mensagens);
      }
      switch (r) {
        case RespostaTexto(:final texto):
          _conteudos.add({
            'role': 'model',
            'parts': [
              {'text': texto},
            ],
          });
          mensagens = [
            ...mensagens,
            MensagemTrevia(doTrevia: true, texto: texto, cartao: cartao, artigos: artigosDe(texto)),
          ];
          emit(EstadoTrevia(mensagens: mensagens));
          return;
        case RespostaErro(:final mensagem):
          _desfazerPergunta();
          emit(EstadoTrevia(mensagens: [...mensagens, MensagemTrevia(doTrevia: true, texto: mensagem, erro: true)]));
          return;
        case RespostaFerramentas(:final chamadas, :final conteudo):
          if (rodada == _maxRodadas || ferramentas == null) break;
          emit(EstadoTrevia(mensagens: mensagens, pensando: true, fazendo: _rotulos[chamadas.first.nome]));
          final respostas = <Map<String, Object?>>[];
          for (final c in chamadas) {
            final res = ferramentas.executar(c.nome, c.args);
            cartao ??= res.cartao;
            respostas.add({
              'functionResponse': {'name': c.nome, 'response': res.dados},
            });
          }
          _conteudos
            ..add(conteudo)
            ..add({'role': 'user', 'parts': respostas});
          continue;
      }
      break;
    }
    _desfazerPergunta();
    emit(
      EstadoTrevia(
        mensagens: [
          ...mensagens,
          const MensagemTrevia(
            doTrevia: true,
            texto: 'Não consegui montar essa resposta agora. Tente perguntar de outro jeito.',
            erro: true,
          ),
        ],
      ),
    );
  }

  static const _pausaAntesDeRepetir = Duration(milliseconds: 800);

  Future<RespostaTrevia> _enviarUmaVez(
    ContextoTrevia contexto,
    String? resumo,
    CartaoProximoJogo? Function() cartao,
    List<MensagemTrevia> mensagens,
  ) => _repositorio.enviar(
    temporada: contexto.temporada,
    categoria: contexto.categoria,
    perfil: contexto.perfil,
    quem: contexto.quem,
    resumo: resumo,
    conteudos: List.unmodifiable(_conteudos),
    aoParcial: (ateAgora) {
      if (isClosed) return;
      emit(
        EstadoTrevia(
          mensagens: [...mensagens, MensagemTrevia(doTrevia: true, texto: ateAgora, cartao: cartao())],
          pensando: true,
          escrevendo: true,
        ),
      );
    },
  );

  /// Prepara o servidor quando a conversa abre (não chama a IA).
  void aquecer() => unawaited(_repositorio.aquecer());

  /// Uma pergunta que falhou sai da conversa enviada ao servidor.
  void _desfazerPergunta() {
    final i = _conteudos.lastIndexWhere(
      (c) => c['role'] == 'user' && (c['parts'] as List).any((p) => (p as Map).containsKey('text')),
    );
    if (i >= 0) _conteudos.removeRange(i, _conteudos.length);
  }

  /// Mantém só as últimas falas, começando sempre numa pergunta da pessoa.
  void _aparar() {
    while (_conteudos.length > _maxConteudos) {
      _conteudos.removeAt(0);
      while (_conteudos.isNotEmpty &&
          !(_conteudos.first['role'] == 'user' &&
              (_conteudos.first['parts'] as List).any((p) => (p as Map).containsKey('text')))) {
        _conteudos.removeAt(0);
      }
    }
  }

  void recomecar() {
    _conteudos.clear();
    emit(const EstadoTrevia());
  }
}
