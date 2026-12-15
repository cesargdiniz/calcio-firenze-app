import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/campeoes.dart';
import '../../domain/repositories/temporada_repository.dart';
import '../../domain/usecases/montar_painel.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_text_styles.dart';
import '../torcedor/torcedor_controller.dart';
import '../torcedor/widgets/ficha_jogador.dart';

/// Abre a ficha de hoje de um jogador campeão. Usa o painel da categoria em
/// exibição quando é a mesma; senão, lê a temporada da categoria dele.
Future<void> abrirAtletaCampeao(BuildContext context, AtletaAtual atleta) async {
  final status = context.read<TorcedorController?>()?.state;
  Painel? painel;
  if (status is TorcedorPronto && status.painel.categoria == atleta.categoria) {
    painel = status.painel;
  } else {
    final repo = context.read<TemporadaRepository?>();
    if (repo == null) return;
    try {
      final dados = await repo.observar(atleta.categoria.temporadaId).first;
      painel = MontarPainel()(dados);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível abrir o jogador agora.')),
        );
      }
      return;
    }
  }
  if (!context.mounted) return;
  await abrirJogador(context, painel, atleta.pessoaId);
}

/// Nome de um jogador campeão: com vínculo a um elenco de hoje, vira botão
/// que abre a ficha dele.
class NomeCampeao extends StatelessWidget {
  final JogadorCampeao jogador;
  const NomeCampeao(this.jogador, {super.key});

  @override
  Widget build(BuildContext context) {
    final atleta = jogador.atleta;
    if (atleta == null) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppColors.cartao,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.linha),
        ),
        child: Text(jogador.nome, style: AppTextStyles.corpo),
      );
    }
    return Semantics(
      button: true,
      label: 'Ver ${jogador.nome} no elenco de hoje',
      excludeSemantics: true,
      child: Material(
        color: AppColors.verdeSuave,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => abrirAtletaCampeao(context, atleta),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(jogador.nome, style: AppTextStyles.corpo.copyWith(color: AppColors.verde, fontWeight: FontWeight.w600)),
                const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.verde),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Selo da ficha do atleta: os títulos dele, um por linha.
class TitulosDoAtleta extends StatelessWidget {
  final List<TituloDoAtleta> titulos;
  const TitulosDoAtleta(this.titulos, {super.key});

  @override
  Widget build(BuildContext context) {
    final n = titulos.length;
    return Semantics(
      label: 'Campeão $n ${n == 1 ? 'vez' : 'vezes'}: '
          '${titulos.map((t) => '${t.categoria.nome} ${t.titulo.ano}, ${t.titulo.campeao}').join('; ')}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.amareloSuave,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.emoji_events_rounded, color: AppColors.amareloEscuro, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    n == 1 ? 'Campeão 1 vez' : 'Campeão $n vezes',
                    style: AppTextStyles.nome.copyWith(color: AppColors.tinta),
                  ),
                  const SizedBox(height: 2),
                  for (final t in titulos)
                    Text(
                      '${t.categoria.nome} ${t.titulo.ano} · ${t.titulo.campeao}',
                      style: AppTextStyles.pequeno,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
