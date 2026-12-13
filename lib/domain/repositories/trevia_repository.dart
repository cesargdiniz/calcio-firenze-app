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

final class RespostaErro extends RespostaTrevia {
  final String mensagem;
  const RespostaErro(this.mensagem);
}

abstract interface class TreviaRepository {
  /// Falso quando o app foi publicado sem o endereço da Trev.ia.
  bool get disponivel;

  /// [conteudos] no formato do Gemini: `{role, parts}`.
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
  });
}

/// Sem Trev.ia (testes, ou app sem endereço configurado).
class TreviaDesligado implements TreviaRepository {
  const TreviaDesligado();

  @override
  bool get disponivel => false;

  @override
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
  }) async => const RespostaErro('A Trev.ia ainda não está disponível.');
}
