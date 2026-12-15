import 'package:material_ui/material_ui.dart';

import '../../domain/entities/campeoes.dart';
import '../../domain/entities/categoria.dart';
import '../../shared/layout/folha.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_text_styles.dart';
import 'atleta_campeao.dart';

/// Abre o campinho com a escalação do time campeão: folha de baixo no
/// celular, painel pela direita no computador.
Future<void> abrirEscalacao(BuildContext context, Categoria categoria, TituloTemporada t) =>
    abrirFolha<void>(context, (_) => EscalacaoCampeao(categoria: categoria, titulo: t));

/// Titulares no campo (goleiro e 2-2-1) e reservas por posição.
class EscalacaoCampeao extends StatelessWidget {
  final Categoria categoria;
  final TituloTemporada titulo;
  const EscalacaoCampeao({super.key, required this.categoria, required this.titulo});

  @override
  Widget build(BuildContext context) {
    final lateral = FolhaLateral.ativa(context);
    final reservas = titulo.reservas;
    return SafeArea(
      top: lateral,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, lateral ? 24 : 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Padding(
                  padding: EdgeInsets.only(top: 2),
                  child: Icon(Icons.emoji_events_rounded, color: AppColors.amarelo, size: 28),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(titulo.campeao, style: AppTextStyles.tituloTela.copyWith(fontSize: 24)),
                      Text(
                        'Campeão ${categoria.nome} ${titulo.ano}',
                        style: AppTextStyles.subtitulo,
                      ),
                    ],
                  ),
                ),
                if (lateral)
                  IconButton(
                    tooltip: 'Fechar',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            if (titulo.titulares.isNotEmpty)
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: _Campo(titulo: titulo),
                ),
              )
            else ...[
              // Sem titulares informados: o elenco numa lista só.
              Text('Elenco (${titulo.elenco.length})', style: AppTextStyles.tituloSecao),
              const SizedBox(height: AppSpacing.sm),
              _Nomes(titulo.elenco),
            ],
            if (titulo.elenco.any((j) => j.atleta != null)) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Toque num nome em verde para ver o jogador no elenco de hoje.',
                textAlign: TextAlign.center,
                style: AppTextStyles.pequeno.copyWith(color: AppColors.texto2),
              ),
            ],
            if (titulo.premios.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              Text('Premiações de ${titulo.ano}', style: AppTextStyles.tituloSecao),
              const SizedBox(height: AppSpacing.sm),
              for (final p in titulo.premios)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      const Icon(Icons.military_tech_rounded, color: AppColors.amarelo, size: 22),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          p.premio,
                          style: AppTextStyles.rotulo.copyWith(color: AppColors.texto2),
                        ),
                      ),
                      Text(
                        p.time == null ? p.nome : '${p.nome} (${p.time})',
                        style: AppTextStyles.nome,
                      ),
                    ],
                  ),
                ),
            ],
            if (reservas.isNotEmpty && titulo.titulares.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xl),
              Text('Reservas (${reservas.length})', style: AppTextStyles.tituloSecao),
              const SizedBox(height: AppSpacing.sm),
              _Nomes(reservas),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nomes do elenco lado a lado; os ligados a um elenco de hoje abrem a ficha.
class _Nomes extends StatelessWidget {
  final List<JogadorCampeao> jogadores;
  const _Nomes(this.jogadores);

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 6,
    runSpacing: 6,
    children: [for (final j in jogadores) NomeCampeao(j)],
  );
}

/// Meio campo visto de cima, ataque no alto: atacante, 2 meias, 2 zagueiros
/// e o goleiro.
class _Campo extends StatelessWidget {
  final TituloTemporada titulo;
  const _Campo({required this.titulo});

  /// Lugar de cada titular, em frações da largura e da altura do campo.
  static const _lugares = {
    PosicaoCampeao.ataque: [Offset(0.5, 0.17)],
    PosicaoCampeao.meia: [Offset(0.27, 0.41), Offset(0.73, 0.41)],
    PosicaoCampeao.zagueiro: [Offset(0.27, 0.65), Offset(0.73, 0.65)],
    PosicaoCampeao.goleiro: [Offset(0.5, 0.87)],
  };

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 0.72,
    child: LayoutBuilder(
      builder: (context, box) {
        final jogadores = <Widget>[];
        for (final MapEntry(key: posicao, value: lugares) in _lugares.entries) {
          final nomes = titulo.titularesDe(posicao);
          for (final (i, j) in nomes.indexed) {
            if (i >= lugares.length) break;
            final l = nomes.length == 1 && lugares.length > 1 ? const Offset(0.5, 0) : lugares[i];
            final y = lugares[i].dy;
            jogadores.add(
              Positioned(
                left: l.dx * box.maxWidth - 55,
                top: y * box.maxHeight - 22,
                width: 110,
                child: _Jogador(
                  j,
                  camisa: Color(titulo.cor ?? 0xFF008E44),
                  numero: Color(titulo.corNumero ?? 0xFFFFFFFF),
                ),
              ),
            );
          }
        }
        return Semantics(
          label: 'Titulares: ${titulo.titulares.map((j) => '${j.numero ?? ''} ${j.nome}, ${j.posicao?.nome ?? ''}').join('; ')}',
          excludeSemantics: true,
          child: ClipRRect(
            borderRadius: AppRadius.cartao,
            child: CustomPaint(
              painter: const _LinhasDoCampo(),
              child: Stack(children: jogadores),
            ),
          ),
        );
      },
    ),
  );
}

class _Jogador extends StatelessWidget {
  final JogadorCampeao j;
  final Color camisa;
  final Color numero;
  const _Jogador(this.j, {required this.camisa, required this.numero});

  @override
  Widget build(BuildContext context) {
    final partes = j.nome.split(' ');
    final iniciais = partes.length > 1
        ? '${partes.first[0]}${partes.last[0]}'
        : j.nome.substring(0, j.nome.length < 2 ? j.nome.length : 2);
    // Número da camisa; sem número, as iniciais.
    final marca = j.numero?.toString() ?? iniciais.toUpperCase();
    final atleta = j.atleta;
    final jogador = Column(
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: camisa,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
            boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 6, offset: Offset(0, 2))],
          ),
          child: Text(
            marca,
            style: AppTextStyles.nome.copyWith(
              fontSize: j.numero == null ? 13 : 16,
              color: numero,
            ),
          ),
        ),
        const SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
            color: j.atleta == null ? const Color(0x99000000) : const Color(0xE6FFFFFF),
            borderRadius: BorderRadius.all(Radius.circular(6)),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: Text(
              j.noCampo,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.rotulo.copyWith(
                color: j.atleta == null ? Colors.white : AppColors.verde,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ],
    );
    if (atleta == null) return jogador;
    return Semantics(
      button: true,
      label: 'Ver ${j.nome} no elenco de hoje',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => abrirAtletaCampeao(context, atleta),
        child: jogador,
      ),
    );
  }
}

/// Gramado listrado com as linhas de meio campo, grande área e gol.
class _LinhasDoCampo extends CustomPainter {
  const _LinhasDoCampo();

  @override
  void paint(Canvas canvas, Size s) {
    const claro = Color(0xFF2E9E57);
    const escuro = Color(0xFF278C4C);
    const faixas = 8;
    for (var i = 0; i < faixas; i++) {
      canvas.drawRect(
        Rect.fromLTWH(0, s.height * i / faixas, s.width, s.height / faixas + 1),
        Paint()..color = i.isEven ? claro : escuro,
      );
    }
    final linha = Paint()
      ..color = const Color(0xCCFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    const m = 10.0;
    canvas.drawRect(Rect.fromLTWH(m, m, s.width - 2 * m, s.height - 2 * m), linha);
    // Linha e círculo do meio campo, no alto.
    canvas.drawArc(
      Rect.fromCircle(center: Offset(s.width / 2, m), radius: s.width * 0.16),
      0,
      3.1416,
      false,
      linha,
    );
    // Grande área, pequena área e gol, embaixo.
    final area = s.width * 0.62;
    canvas.drawRect(
      Rect.fromLTWH((s.width - area) / 2, s.height - m - s.height * 0.2, area, s.height * 0.2),
      linha,
    );
    final pequena = s.width * 0.3;
    canvas.drawRect(
      Rect.fromLTWH((s.width - pequena) / 2, s.height - m - s.height * 0.08, pequena, s.height * 0.08),
      linha,
    );
  }

  @override
  bool shouldRepaint(_LinhasDoCampo oldDelegate) => false;
}
