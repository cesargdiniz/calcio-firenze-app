import 'package:calcio_regras/calcio_regras.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/temporada.dart';
import '../../../shared/layout/tela_larga.dart';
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

/// Resultado do jogo para o time: 1 vitória, 0 empate, -1 derrota; nulo se
/// não encerrado. No mata-mata, o empate vai para os pênaltis.
int? resultadoPara(Partida p, String timeId) {
  final s = p.sumula;
  if (!p.encerrada || s == null) return null;
  final casa = p.mandanteId == timeId;
  var a = casa ? s.golsMandante : s.golsVisitante;
  var b = casa ? s.golsVisitante : s.golsMandante;
  if (a == b && s.penaltis != null) {
    a = casa ? s.penaltis!.mandante : s.penaltis!.visitante;
    b = casa ? s.penaltis!.visitante : s.penaltis!.mandante;
  }
  return a.compareTo(b);
}

/// Jogos › Por time: escolhe o time (grade de escudos, sem rolagem lateral)
/// e vê todos os jogos dele na temporada, com a campanha resumida e o filtro
/// 1º turno, 2º turno e mata-mata.
class JogosPorTime extends StatefulWidget {
  final List<Partida> partidas;
  final List<Time> times;
  final String local;

  /// Time aberto primeiro (o do participante, se houver).
  final String? timeInicial;
  final void Function(Partida partida) onAbrir;

  /// No computador, os jogos ficam em grade.
  final bool largo;

  const JogosPorTime({
    super.key,
    required this.partidas,
    required this.times,
    required this.local,
    required this.onAbrir,
    this.timeInicial,
    this.largo = false,
  });

  @override
  State<JogosPorTime> createState() => _JogosPorTimeState();
}

class _JogosPorTimeState extends State<JogosPorTime> {
  late String? _timeId = widget.times.any((t) => t.id == widget.timeInicial)
      ? widget.timeInicial
      : null;
  FiltroPartidas _filtro = FiltroPartidas.todas;

  Time? _time(String id) => widget.times.where((t) => t.id == id).firstOrNull;

  /// Grade de escudos que cabe na largura: uma fileira se der, senão duas
  /// fileiras iguais (10 times = 2 × 5 no celular), senão três.
  Widget _seletor(List<Time> times) => LayoutBuilder(
    key: const ValueKey('escolher-time-jogos'),
    builder: (context, box) {
      const espaco = AppSpacing.sm;
      double largura(int colunas) => (box.maxWidth - espaco * (colunas - 1)) / colunas;
      final n = times.length;
      var colunas = n;
      if (largura(colunas) < 60) colunas = (n / 2).ceil();
      if (largura(colunas) < 48) colunas = (n / 3).ceil();
      final lado = largura(colunas).clamp(40.0, 72.0);
      return Wrap(
        spacing: espaco,
        runSpacing: espaco,
        children: [
          for (final t in times)
            _BotaoTime(
              key: ValueKey('time-${t.id}'),
              time: t,
              largura: lado,
              escolhido: t.id == _timeId,
              onTap: () => setState(() {
                _timeId = t.id;
                _filtro = FiltroPartidas.todas;
              }),
            ),
        ],
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final times = [...widget.times]..sort((a, b) => a.nome.compareTo(b.nome));
    final timeId = _timeId;
    final time = timeId == null ? null : _time(timeId);
    if (time == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Escolha o time', style: AppTextStyles.rotulo),
          const SizedBox(height: AppSpacing.sm),
          _seletor(times),
        ],
      );
    }
    final todas = partidasDoTime(widget.partidas, time.id);
    final grupos = {for (final p in todas) FiltroPartidas.grupoDe(p)};
    final filtros = [FiltroPartidas.todas, ...FiltroPartidas.values.where(grupos.contains)];
    final filtro = filtros.contains(_filtro) ? _filtro : FiltroPartidas.todas;
    final resultados = [for (final p in todas) resultadoPara(p, time.id)].whereType<int>();
    final v = resultados.where((r) => r > 0).length;
    final e = resultados.where((r) => r == 0).length;
    final d = resultados.where((r) => r < 0).length;
    final faltam = todas.length - resultados.length;

    Widget card(Partida p) {
      final m = _time(p.mandanteId);
      final vis = _time(p.visitanteId);
      if (m == null || vis == null) return const SizedBox.shrink();
      return CardJogo(
        key: ValueKey('partida-${p.id}'),
        partida: p,
        mandante: m,
        visitante: vis,
        local: p.local ?? widget.local,
        onTapTime: (id) => setState(() => _timeId = id),
        onTap: () => widget.onAbrir(p),
      );
    }

    Widget lista(Iterable<Partida> jogos) => widget.largo
        ? GradeLarga(children: [for (final p in jogos) card(p)])
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final p in jogos) ...[card(p), const SizedBox(height: AppSpacing.md)],
            ],
          );

    final cabecalho = Cartao(
      key: const ValueKey('cabecalho-time-jogos'),
      child: Row(
        children: [
          Escudo(time, tamanho: 56),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(time.nome, style: AppTextStyles.tituloSecao),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  todas.isEmpty
                      ? 'Sem jogos ainda'
                      : resultados.isEmpty
                      ? '${todas.length} jogos · nenhum disputado ainda'
                      : '$v V · $e E · $d D'
                            '${faltam > 0 ? ' · $faltam por jogar' : ''}',
                  style: AppTextStyles.corpo.copyWith(color: AppColors.texto2),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _seletor(times),
        const SizedBox(height: AppSpacing.lg),
        cabecalho,
        const SizedBox(height: AppSpacing.md),
        if (todas.isEmpty)
          const ListaVazia(
            icone: Icons.event_outlined,
            titulo: 'Sem jogos ainda',
            texto: 'Os jogos do time aparecem aqui quando a Organização sortear o turno.',
          )
        else ...[
          if (filtros.length > 2)
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final f in filtros)
                  ChipFiltro(f.rotulo, ativo: f == filtro, onTap: () => setState(() => _filtro = f)),
              ],
            ),
          if (filtro == FiltroPartidas.todas)
            for (final g in FiltroPartidas.values.where(grupos.contains)) ...[
              TituloSecao(g.rotulo),
              lista(todas.where((p) => FiltroPartidas.grupoDe(p) == g)),
            ]
          else ...[
            TituloSecao(filtro.rotulo),
            lista(todas.where((p) => FiltroPartidas.grupoDe(p) == filtro)),
          ],
        ],
      ],
    );
  }
}

/// Escudo com a sigla, para escolher o time.
class _BotaoTime extends StatelessWidget {
  final Time time;
  final bool escolhido;
  final double largura;
  final VoidCallback onTap;
  const _BotaoTime({
    super.key,
    required this.time,
    required this.escolhido,
    required this.onTap,
    this.largura = 64,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: escolhido,
    label: time.nome,
    excludeSemantics: true,
    child: Tooltip(
      message: time.nome,
      child: Material(
        color: escolhido ? AppColors.verdeSuave : AppColors.cartao,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.botao,
          side: BorderSide(
            color: escolhido ? AppColors.verde : AppColors.linha,
            width: escolhido ? 2 : 1,
          ),
        ),
        child: InkWell(
          customBorder: const RoundedRectangleBorder(borderRadius: AppRadius.botao),
          onTap: onTap,
          child: SizedBox(
            width: largura,
            height: largura + 4,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Escudo(time, tamanho: (largura * 0.5).clamp(24.0, 32.0)),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  time.sigla,
                  style: AppTextStyles.pequeno.copyWith(
                    fontWeight: FontWeight.w700,
                    color: escolhido ? AppColors.verde : AppColors.texto2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
