import 'dart:async';

import '../entities/configuracao_ia.dart';

abstract interface class ConfiguracaoIaRepository {
  Stream<ConfiguracaoIa> observar(String temporadaId);
  Future<void> salvar(String temporadaId, ConfiguracaoIa configuracao);
}

/// Em memória (testes e demonstração).
class MemoriaConfiguracaoIaRepository implements ConfiguracaoIaRepository {
  final _dados = <String, ConfiguracaoIa>{};
  final _mudou = StreamController<String>.broadcast();

  MemoriaConfiguracaoIaRepository([Map<String, ConfiguracaoIa>? iniciais]) {
    if (iniciais != null) _dados.addAll(iniciais);
  }

  @override
  Stream<ConfiguracaoIa> observar(String temporadaId) async* {
    yield _dados[temporadaId] ?? const ConfiguracaoIa();
    yield* _mudou.stream.where((t) => t == temporadaId).map((_) => _dados[temporadaId]!);
  }

  @override
  Future<void> salvar(String temporadaId, ConfiguracaoIa configuracao) async {
    _dados[temporadaId] = ConfiguracaoIa(
      instrucoes: configuracao.instrucoes,
      documentos: configuracao.documentos,
      atualizadoEm: DateTime.now(),
    );
    _mudou.add(temporadaId);
  }
}
