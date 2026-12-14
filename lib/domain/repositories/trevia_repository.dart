/// Conversa com a Trev.ia, a IA do Calcio Firenze.
///
/// O servidor (Cloudflare Worker) só repassa a conversa ao Gemini. Quando a
/// IA precisa de um dado, devolve [RespostaFerramentas]: o app executa as
/// ferramentas com os próprios dados ([FerramentasTrevia]) e manda de novo.
library;

sealed class RespostaTrevia {
  const RespostaTrevia();
}

final class RespostaTexto extends RespostaTrevia {
  final String texto;
  const RespostaTexto(this.texto);
}

final class ChamadaFerramenta {
  final String nome;
  final Map<String, Object?> args;
  const ChamadaFerramenta(this.nome, this.args);
}

final class RespostaFerramentas extends RespostaTrevia {
  final List<ChamadaFerramenta> chamadas;

  /// A vez da IA, como veio (vai de volta na conversa).
  final Map<String, Object?> conteudo;
  const RespostaFerramentas(this.chamadas, this.conteudo);
}

/// Quem está perguntando: só o primeiro nome, o time e o papel. Nunca
/// e-mail, telefone ou documento.
final class QuemPergunta {
  final String? nome;
  final String? time;
  final String? papel;
  const QuemPergunta({this.nome, this.time, this.papel});

  static String primeiroNome(String completo) => completo.trim().split(RegExp(r'\s+')).first;

  Map<String, String> toJson() => {
    if (nome != null && nome!.trim().isNotEmpty) 'nome': primeiroNome(nome!),
    if (time != null && time!.trim().isNotEmpty) 'time': time!.trim(),
    if (papel != null) 'papel': papel!,
  };
}

final class RespostaErro extends RespostaTrevia {
  final String mensagem;

  /// Falha passageira (sobrecarga, demora, rede): vale tentar de novo.
  final bool repetir;
  const RespostaErro(this.mensagem, {this.repetir = false});
}

abstract interface class TreviaRepository {
  /// Falso quando o app foi publicado sem o endereço da Trev.ia.
  bool get disponivel;

  /// Avisa o servidor de que uma conversa vai começar (deixa tudo pronto).
  /// Não chama a IA e nunca falha.
  Future<void> aquecer();

  /// [conteudos] no formato do Gemini: `{role, parts}`. [resumo] é a ficha
  /// pública do campeonato ([FerramentasTrevia.resumo]). Com [aoParcial], o texto
  /// chega aos pedaços enquanto a IA escreve (o callback recebe o texto todo até ali).
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
    QuemPergunta? quem,
    String? resumo,
    void Function(String textoAteAgora)? aoParcial,
  });
}

/// Sem Trev.ia (testes, ou app sem endereço configurado).
class TreviaDesligado implements TreviaRepository {
  const TreviaDesligado();

  @override
  bool get disponivel => false;

  @override
  Future<void> aquecer() async {}

  @override
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
    QuemPergunta? quem,
    String? resumo,
    void Function(String textoAteAgora)? aoParcial,
  }) async => const RespostaErro('A Trev.ia ainda não está disponível.');
}
