import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/campeoes.dart';
import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/dewson_repository.dart';
import '../../domain/usecases/ferramentas_dewson.dart';
import '../../domain/usecases/montar_painel.dart';
import '../../domain/usecases/montar_situacao.dart';

/// Uma fala na conversa.
class MensagemDewson {
  final bool doDewson;
  final String texto;
  final CartaoProximoJogo? cartao;

  /// Artigos do regulamento citados ("69", "73.1").
  final List<String> artigos;
  final bool erro;

  const MensagemDewson({
    required this.doDewson,
    required this.texto,
    this.cartao,
    this.artigos = const [],
    this.erro = false,
  });
}

class EstadoDewson {
  final List<MensagemDewson> mensagens;
  final bool pensando;

  /// O que o Dewson está fazendo agora ("consultando a tabela…").
  final String? fazendo;

  const EstadoDewson({this.mensagens = const [], this.pensando = false, this.fazendo});
}

/// Contexto lido na hora da pergunta: categoria, perfil e dados públicos.
class ContextoDewson {
  final String categoria;
  final String perfil;
  final Painel? painel;
  final SituacaoPessoa? eu;
  final List<SumulaAoVivo> aoVivo;
  final List<TituloTemporada> campeoes;
  const ContextoDewson({
    required this.categoria,
    required this.perfil,
    this.painel,
    this.eu,
    this.aoVivo = const [],
    this.campeoes = const [],
  });
}

/// Conversa com o Dewson. Executa no app as ferramentas que a IA pede.
class DewsonController extends Cubit<EstadoDewson> {
  final DewsonRepository _repositorio;

  /// Conversa no formato do Gemini (só as últimas falas vão ao servidor).
  final List<Map<String, Object?>> _conteudos = [];

  static const _maxRodadas = 4;
  static const _maxConteudos = 20;

  DewsonController(this._repositorio) : super(const EstadoDewson());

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

  Future<void> perguntar(String texto, ContextoDewson contexto) async {
    final pergunta = texto.trim();
    if (pergunta.isEmpty || state.pensando) return;
    final limitada = pergunta.length > 1000 ? pergunta.substring(0, 1000) : pergunta;
    _conteudos.add({
      'role': 'user',
      'parts': [
        {'text': limitada},
      ],
    });
    var mensagens = [...state.mensagens, MensagemDewson(doDewson: false, texto: limitada)];
    emit(EstadoDewson(mensagens: mensagens, pensando: true));

    CartaoProximoJogo? cartao;
    for (var rodada = 0; rodada <= _maxRodadas; rodada++) {
      _aparar();
      final r = await _repositorio.enviar(
        categoria: contexto.categoria,
        perfil: contexto.perfil,
        conteudos: List.unmodifiable(_conteudos),
      );
      if (isClosed) return;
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
            MensagemDewson(doDewson: true, texto: texto, cartao: cartao, artigos: artigosDe(texto)),
          ];
          emit(EstadoDewson(mensagens: mensagens));
          return;
        case RespostaErro(:final mensagem):
          _desfazerPergunta();
          emit(EstadoDewson(mensagens: [...mensagens, MensagemDewson(doDewson: true, texto: mensagem, erro: true)]));
          return;
        case RespostaFerramentas(:final chamadas, :final conteudo):
          if (rodada == _maxRodadas || contexto.painel == null) break;
          emit(EstadoDewson(mensagens: mensagens, pensando: true, fazendo: _rotulos[chamadas.first.nome]));
          final ferramentas = FerramentasDewson(
            contexto.painel!,
            eu: contexto.eu,
            aoVivo: contexto.aoVivo,
            campeoes: contexto.campeoes,
          );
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
      EstadoDewson(
        mensagens: [
          ...mensagens,
          const MensagemDewson(
            doDewson: true,
            texto: 'Não consegui montar essa resposta agora. Tente perguntar de outro jeito.',
            erro: true,
          ),
        ],
      ),
    );
  }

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
    emit(const EstadoDewson());
  }
}
