/// Configurações da Trev.ia de uma categoria, editadas pela Organização em
/// Gestão › Configurações da IA (`temporadas/{t}/ia/config`).
///
/// Tudo aqui é público para quem usa o app (é o que a IA conta a qualquer
/// pessoa): nada de telefone, CPF, valores internos ou senhas.
class DocumentoIa {
  final String titulo;

  /// Texto colado no app.
  final String? texto;

  /// ID de um Google Doc "qualquer pessoa com o link: leitor".
  final String? googleDoc;

  const DocumentoIa({required this.titulo, this.texto, this.googleDoc});

  bool get ehGoogleDoc => googleDoc != null && googleDoc!.isNotEmpty;

  int get caracteres => texto?.length ?? 0;

  Map<String, Object?> paraMapa() => {
    'titulo': titulo,
    if (texto != null && texto!.isNotEmpty) 'texto': texto,
    if (ehGoogleDoc) 'googleDoc': googleDoc,
  };

  static DocumentoIa deMapa(Map<String, Object?> m) => DocumentoIa(
    titulo: (m['titulo'] as String?) ?? 'Documento',
    texto: m['texto'] as String?,
    googleDoc: m['googleDoc'] as String?,
  );

  /// Tira o ID de um link do Google Docs (ou aceita o próprio ID).
  static String? idDoGoogleDoc(String linkOuId) {
    final t = linkOuId.trim();
    final m = RegExp(r'/document/d/([A-Za-z0-9_-]{20,100})').firstMatch(t);
    if (m != null) return m.group(1);
    return RegExp(r'^[A-Za-z0-9_-]{20,100}$').hasMatch(t) ? t : null;
  }
}

class ConfiguracaoIa {
  final String instrucoes;
  final List<DocumentoIa> documentos;
  final DateTime? atualizadoEm;

  const ConfiguracaoIa({this.instrucoes = '', this.documentos = const [], this.atualizadoEm});

  static const limiteInstrucoes = 4000;
  static const limiteDocumentos = 8;
  static const limiteTextoDocumento = 30000;
  static const limiteTextoTotal = 60000;

  int get caracteresColados => documentos.fold(0, (s, d) => s + d.caracteres);

  /// Motivo para não salvar, ou nulo se está tudo dentro dos limites.
  String? get problema {
    if (instrucoes.length > limiteInstrucoes) return 'As instruções passam de $limiteInstrucoes caracteres.';
    if (documentos.length > limiteDocumentos) return 'No máximo $limiteDocumentos documentos.';
    for (final d in documentos) {
      if (d.titulo.trim().isEmpty) return 'Todo documento precisa de um título.';
      if (d.caracteres > limiteTextoDocumento) return '"${d.titulo}" passa de $limiteTextoDocumento caracteres.';
    }
    if (caracteresColados > limiteTextoTotal) return 'Os textos colados passam de $limiteTextoTotal caracteres no total.';
    return null;
  }

  ConfiguracaoIa copiar({String? instrucoes, List<DocumentoIa>? documentos}) => ConfiguracaoIa(
    instrucoes: instrucoes ?? this.instrucoes,
    documentos: documentos ?? this.documentos,
    atualizadoEm: atualizadoEm,
  );
}
