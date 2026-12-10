import '../entities/sumula_ao_vivo.dart';

/// Súmula preenchida durante o jogo e o pedido de assinatura do árbitro.
abstract interface class SumulaAoVivoRepository {
  /// Súmula ao vivo do jogo; nula se ainda não foi começada.
  Stream<SumulaAoVivo?> observar(String temporadaId, String partidaId);

  /// Súmulas ao vivo ainda não publicadas (o Torcedor acompanha por elas).
  Stream<List<SumulaAoVivo>> observarEmAndamento(String temporadaId);

  Future<void> salvar(String temporadaId, SumulaAoVivo sumula);

  /// Descarta a súmula ao vivo (antes de publicar).
  Future<void> excluir(String temporadaId, String partidaId);

  /// Grava o pedido que o árbitro abre pelo link.
  Future<void> criarPedido(PedidoAssinatura pedido);

  /// Apaga o pedido (súmula corrigida depois do envio): o link deixa de valer.
  Future<void> excluirPedido(String codigo);

  /// Pedido de assinatura pelo código do link; nulo se não existir.
  Stream<PedidoAssinatura?> observarPedido(String codigo);

  /// O árbitro assina (uma vez só), com as observações dele.
  Future<void> assinar(String codigo, String observacoes);
}
