/// Conversa com o Dewson, a IA do Calcio Firenze.
///
/// O servidor (Cloudflare Worker) só repassa a conversa ao Gemini. Quando a
/// IA precisa de um dado, devolve [RespostaFerramentas]: o app executa as
/// ferramentas com os próprios dados ([FerramentasDewson]) e manda de novo.
library;

sealed class RespostaDewson {
  const RespostaDewson();
}

final class RespostaTexto extends RespostaDewson {
  final String texto;
  const RespostaTexto(this.texto);
}

final class ChamadaFerramenta {
  final String nome;
  final Map<String, Object?> args;
  const ChamadaFerramenta(this.nome, this.args);
}

final class RespostaFerramentas extends RespostaDewson {
  final List<ChamadaFerramenta> chamadas;

  /// A vez da IA, como veio (vai de volta na conversa).
  final Map<String, Object?> conteudo;
  const RespostaFerramentas(this.chamadas, this.conteudo);
}

final class RespostaErro extends RespostaDewson {
  final String mensagem;
  const RespostaErro(this.mensagem);
}

abstract interface class DewsonRepository {
  /// Falso quando o app foi publicado sem o endereço do Dewson.
  bool get disponivel;

  /// [conteudos] no formato do Gemini: `{role, parts}`.
  Future<RespostaDewson> enviar({
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
  });
}

/// Sem Dewson (testes, ou app sem endereço configurado).
class DewsonDesligado implements DewsonRepository {
  const DewsonDesligado();

  @override
  bool get disponivel => false;

  @override
  Future<RespostaDewson> enviar({
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
  }) async => const RespostaErro('O Dewson ainda não está disponível.');
}
