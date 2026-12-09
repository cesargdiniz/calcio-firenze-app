import 'package:calcio_regras/calcio_regras.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/usecases/montar_painel.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/card_jogo.dart';

/// Recorte dos jogos do time.
enum FiltroPartidas {
  todas('Todas'),
  turno1('1º turno'),
  turno2('2º turno'),
  mataMata('Mata-mata');

  final String rotulo;
  const FiltroPartidas(this.rotulo);

  /// Grupo em que a partida aparece (nulo em [todas]).
  static FiltroPartidas grupoDe(Partida p) => p.fase.eliminatoria
      ? mataMata
      : (p.turno == 1 ? turno1 : turno2);
}

/// Jogos do time na temporada, do 1º turno ao mata-mata, em ordem de data.
List<Partida> partidasDoTime(Painel painel, String timeId) => [
  for (final p in painel.partidas)
    if (p.mandanteId == timeId || p.visitanteId == timeId) p,
]..sort((a, b) => a.inicio.compareTo(b.inicio));

/// Aba "Partidas" da tela do time: filtro por turno e mata-mata e a lista
/// de jogos, com placar dos encerrados.
class PartidasDoTime extends StatefulWidget {
  final Painel painel;
  final String timeId;
  const PartidasDoTime({super.key, required this.painel, required this.timeId});

  @override
  State<PartidasDoTime> createState() => _PartidasDoTimeState();
}

class _PartidasDoTimeState extends State<PartidasDoTime> {
  FiltroPartidas _filtro = FiltroPartidas.todas;

  @override
  Widget build(BuildContext context) {
    final painel = widget.painel;
    final todas = partidasDoTime(painel, widget.timeId);
    if (todas.isEmpty) {
      return const ListaVazia(
        icone: Icons.event_outlined,
        titulo: 'Sem jogos ainda',
        texto: 'Os jogos do time aparecem aqui quando a Organização sortear o turno.',
      );
    }
    final grupos = {for (final p in todas) FiltroPartidas.grupoDe(p)};
    final filtros = [FiltroPartidas.todas, ...FiltroPartidas.values.where(grupos.contains)];
    final filtro = filtros.contains(_filtro) ? _filtro : FiltroPartidas.todas;

    Widget card(Partida p) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: CardJogo(
        key: ValueKey('partida-${p.id}'),
        partida: p,
        mandante: painel.time(p.mandanteId),
        visitante: painel.time(p.visitanteId),
        local: painel.local,
        onTapTime: (id) {
          if (id != widget.timeId) context.push('/time/$id?aba=partidas');
        },
        onTap: () => context.push('/time/${widget.timeId}/jogo/${p.id}'),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in filtros) ...[
                ChipFiltro(f.rotulo, ativo: f == filtro, onTap: () => setState(() => _filtro = f)),
                const SizedBox(width: AppSpacing.sm),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        if (filtro == FiltroPartidas.todas)
          for (final g in FiltroPartidas.values.where(grupos.contains)) ...[
            TituloSecao(g.rotulo),
            for (final p in todas.where((p) => FiltroPartidas.grupoDe(p) == g)) card(p),
          ]
        else
          for (final p in todas.where((p) => FiltroPartidas.grupoDe(p) == filtro)) card(p),
      ],
    );
  }
}
