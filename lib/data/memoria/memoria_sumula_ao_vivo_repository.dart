import 'dart:async';

import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/sumula_ao_vivo_repository.dart';

/// Súmulas ao vivo em memória, para testes e para rodar sem Firebase.
class MemoriaSumulaAoVivoRepository implements SumulaAoVivoRepository {
  final DateTime Function() _agora;
  final Map<String, Map<String, SumulaAoVivo>> _porTemporada = {};
  final Map<String, PedidoAssinatura> pedidos = {};
  final _mudou = StreamController<void>.broadcast();

  MemoriaSumulaAoVivoRepository({DateTime Function()? agora}) : _agora = agora ?? DateTime.now;

  SumulaAoVivo? atual(String temporadaId, String partidaId) =>
      _porTemporada[temporadaId]?[partidaId];

  Stream<T> _sempre<T>(T Function() ler) async* {
    yield ler();
    yield* _mudou.stream.map((_) => ler());
  }

  @override
  Stream<SumulaAoVivo?> observar(String temporadaId, String partidaId) =>
      _sempre(() => atual(temporadaId, partidaId));

  @override
  Stream<List<SumulaAoVivo>> observarEmAndamento(String temporadaId) => _sempre(
    () => [
      for (final s in (_porTemporada[temporadaId] ?? const <String, SumulaAoVivo>{}).values)
        if (!s.publicada) s,
    ],
  );

  @override
  Future<void> salvar(String temporadaId, SumulaAoVivo sumula) async {
    (_porTemporada[temporadaId] ??= {})[sumula.partidaId] = sumula;
    _mudou.add(null);
  }

  @override
  Future<void> excluir(String temporadaId, String partidaId) async {
    _porTemporada[temporadaId]?.remove(partidaId);
    _mudou.add(null);
  }

  @override
  Future<void> criarPedido(PedidoAssinatura pedido) async {
    pedidos[pedido.codigo] = pedido;
    _mudou.add(null);
  }

  @override
  Future<void> excluirPedido(String codigo) async {
    pedidos.remove(codigo);
    _mudou.add(null);
  }

  @override
  Stream<PedidoAssinatura?> observarPedido(String codigo) => _sempre(() => pedidos[codigo]);

  @override
  Future<void> assinar(String codigo, String observacoes) async {
    final p = pedidos[codigo];
    if (p == null || p.assinado) throw StateError('Pedido inexistente ou já assinado.');
    pedidos[codigo] = PedidoAssinatura(
      codigo: p.codigo,
      temporadaId: p.temporadaId,
      partidaId: p.partidaId,
      arbitroNome: p.arbitroNome,
      telefoneMascarado: p.telefoneMascarado,
      titulo: p.titulo,
      descricao: p.descricao,
      gols: p.gols,
      cartoes: p.cartoes,
      criadoEm: p.criadoEm,
      expiraEm: p.expiraEm,
      assinadaEm: _agora(),
      observacoes: observacoes,
    );
    _mudou.add(null);
  }
}
