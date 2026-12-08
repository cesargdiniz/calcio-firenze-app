import 'package:material_ui/material_ui.dart';

import '../../../domain/usecases/montar_painel.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../screens/time_screen.dart';
import '../../../shared/layout/tela_larga.dart';
import 'com_painel.dart';

/// Escudos dos times da categoria; cada um abre a tela do time (elenco,
/// campanha e destaques).
class TimesDaCategoria extends StatelessWidget {
  final Painel painel;

  /// Dentro de um bloco que já é cartão (computador), sem cartão próprio.
  final bool emCartao;
  const TimesDaCategoria({super.key, required this.painel, this.emCartao = true});

  @override
  Widget build(BuildContext context) {
    final times = painel.times.values.toList()..sort((a, b) => a.nome.compareTo(b.nome));
    final grade = Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.md,
        alignment: WrapAlignment.spaceEvenly,
        children: [
          for (final t in times)
            Semantics(
              button: true,
              label: 'Ver ${t.nome}: elenco e campanha',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => abrirTime(context, painel, t.id),
                borderRadius: const BorderRadius.all(Radius.circular(12)),
                child: SizedBox(
                  width: 64,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Escudo(t, tamanho: 44),
                        const SizedBox(height: 4),
                        Text(
                          t.nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.pequeno,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    if (!emCartao) return grade;
    return Cartao(padding: const EdgeInsets.all(AppSpacing.md), child: grade);
  }
}

/// Computador: atalho "Times" do menu lateral.
class TimesTorcedorScreen extends StatelessWidget {
  const TimesTorcedorScreen({super.key});

  @override
  Widget build(BuildContext context) => ComPainel(
    builder: (context, painel) => PaginaLarga(
      titulo: 'Times',
      subtitulo: '${painel.nomeTemporada} · toque num time para ver o elenco e as estatísticas',
      principal: [TimesDaCategoria(painel: painel)],
    ),
  );
}
