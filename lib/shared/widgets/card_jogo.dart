import 'package:calcio_regras/calcio_regras.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/temporada.dart';
import '../format.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'basicos.dart';
import 'escudo.dart';
import 'jogos_ao_vivo.dart';

/// Componente "Card/Jogo" do Figma.
class CardJogo extends StatelessWidget {
  final Partida partida;
  final Time mandante;
  final Time visitante;
  final String local;
  final VoidCallback? onTap;

  /// Toque no escudo (abre a tela do time).
  final void Function(String timeId)? onTapTime;

  const CardJogo({
    super.key,
    required this.partida,
    required this.mandante,
    required this.visitante,
    required this.local,
    this.onTap,
    this.onTapTime,
  });

  String get _info {
    final fase = switch (partida.fase) {
      Fase.classificatoria => 'Rodada ${partida.rodada}',
      Fase.quartas => 'Quartas',
      Fase.semifinal => 'Semifinal',
      Fase.finalTurno => 'Final',
      Fase.grandeFinal => 'Grande final',
    };
    return '$fase · ${dataHoraJogo(partida.inicio)}';
  }

  Widget _escudo(Time t) => onTapTime == null
      ? Escudo(t)
      : Semantics(
          button: true,
          label: 'Ver ${t.nome}',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTapTime!(t.id),
            child: Escudo(t),
          ),
        );

  @override
  Widget build(BuildContext context) {
    final s = partida.sumula;
    // Jogo sem súmula publicada, mas com a mesa registrando ao vivo.
    final aoVivo = s == null ? JogosAoVivo.de(context, partida.id) : null;
    final placar = aoVivo != null
        ? '${aoVivo.golsMandante} : ${aoVivo.golsVisitante}'
        : s == null
        ? '×'
        : s.ausenteWo != null
        ? (s.ausenteWo == partida.mandanteId ? '0 : 6' : '6 : 0')
        : '${s.golsMandante} : ${s.golsVisitante}';

    return Cartao(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(_info, style: AppTextStyles.info)),
              aoVivo != null
                  ? Etiqueta(
                      seloAoVivo(aoVivo),
                      cor: Colors.white,
                      fundo: aoVivo.etapa.emJogo ? AppColors.vermelho : AppColors.texto2,
                    )
                  : s == null
                  ? const Etiqueta.neutra('Agendado')
                  : Etiqueta.verde(s.ausenteWo != null ? 'W.O.' : 'Encerrado'),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _escudo(mandante),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  mandante.nome,
                  style: AppTextStyles.nome,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: s == null && aoVivo == null ? Colors.transparent : AppColors.cinzaSuave,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(placar, style: AppTextStyles.placar),
              ),
              Expanded(
                child: Text(
                  visitante.nome,
                  textAlign: TextAlign.end,
                  style: AppTextStyles.nome,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              _escudo(visitante),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(partida.local ?? local, style: AppTextStyles.pequeno),
        ],
      ),
    );
  }
}
