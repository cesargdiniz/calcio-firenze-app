import 'package:calcio_regras/calcio_regras.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/temporada.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/card_jogo.dart';
import '../../../shared/widgets/escudo.dart';

/// Recorte dos jogos do time.
enum FiltroPartidas {
  todas('Todas'),
  turno1('1º turno'),
  turno2('2º turno'),
  mataMata('Mata-mata');

  final String rotulo;
  const FiltroPartidas(this.rotulo);

  /// Grupo em que a partida aparece.
  static FiltroPartidas grupoDe(Partida p) =>
      p.fase.eliminatoria ? mataMata : (p.turno == 1 ? turno1 : turno2);
}

/// Jogos do time na temporada, do 1º turno ao mata-mata, em ordem de data.
List<Partida> partidasDoTime(Iterable<Partida> partidas, String timeId) => [
  for (final p in partidas)
    if (p.mandanteId == timeId || p.visitanteId == timeId) p,
]..sort((a, b) => a.inicio.compareTo(b.inicio));

/// Jogos › Por time: escolhe o time e vê todos os jogos dele na temporada,
/// separados em 1º turno, 2º turno e mata-mata, com placar dos encerrados.
class JogosPorTime extends StatefulWidget {
  final List<Partida> partidas;
  final List<Time> times;
  final String local;

  /// Time aberto primeiro (o do participante, se houver).
  final String? timeInicial;
  final void Function(Partida partida) onAbrir;

  const JogosPorTime({
    super.key,
    required this.partidas,
    required this.times,
    required this.local,
    required this.onAbrir,
    this.timeInicial,
  });

  @override
  State<JogosPorTime> createState() => _JogosPorTimeState();
}

class _JogosPorTimeState extends State<JogosPorTime> {
  late String? _timeId = widget.times.any((t) => t.id == widget.timeInicial)
      ? widget.timeInicial
      : widget.times.firstOrNull?.id;
  FiltroPartidas _filtro = FiltroPartidas.todas;

  Time? _time(String id) => widget.times.where((t) => t.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final times = [...widget.times]..sort((a, b) => a.nome.compareTo(b.nome));
    final timeId = _timeId;
    final seletor = SingleChildScrollView(
      key: const ValueKey('escolher-time-jogos'),
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final t in times) ...[
            ChoiceChip(
              key: ValueKey('time-${t.id}'),
              avatar: Escudo(t, tamanho: 22),
              label: Text(t.nome),
              selected: t.id == timeId,
              showCheckmark: false,
              onSelected: (_) => setState(() => _timeId = t.id),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ],
      ),
    );
    if (timeId == null) return seletor;
    final todas = partidasDoTime(widget.partidas, timeId);
    final grupos = {for (final p in todas) FiltroPartidas.grupoDe(p)};
    final filtros = [FiltroPartidas.todas, ...FiltroPartidas.values.where(grupos.contains)];
    final filtro = filtros.contains(_filtro) ? _filtro : FiltroPartidas.todas;
    final encerradas = todas.where((p) => p.encerrada).length;

    Widget card(Partida p) {
      final m = _time(p.mandanteId);
      final v = _time(p.visitanteId);
      if (m == null || v == null) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.md),
        child: CardJogo(
          key: ValueKey('partida-${p.id}'),
          partida: p,
          mandante: m,
          visitante: v,
          local: p.local ?? widget.local,
          onTapTime: (id) => setState(() => _timeId = id),
          onTap: () => widget.onAbrir(p),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        seletor,
        const SizedBox(height: AppSpacing.md),
        if (todas.isEmpty)
          const ListaVazia(
            icone: Icons.event_outlined,
            titulo: 'Sem jogos ainda',
            texto: 'Os jogos do time aparecem aqui quando a Organização sortear o turno.',
          )
        else ...[
          Text(
            '${todas.length} ${todas.length == 1 ? 'jogo' : 'jogos'} · $encerradas '
            '${encerradas == 1 ? 'encerrado' : 'encerrados'}',
            style: AppTextStyles.pequeno.copyWith(color: AppColors.texto2),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (filtros.length > 2)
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
          if (filtro == FiltroPartidas.todas)
            for (final g in FiltroPartidas.values.where(grupos.contains)) ...[
              TituloSecao(g.rotulo),
              for (final p in todas.where((p) => FiltroPartidas.grupoDe(p) == g)) card(p),
            ]
          else ...[
            TituloSecao(filtro.rotulo),
            for (final p in todas.where((p) => FiltroPartidas.grupoDe(p) == filtro)) card(p),
          ],
        ],
      ],
    );
  }
}
