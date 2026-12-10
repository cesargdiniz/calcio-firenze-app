import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/temporada.dart';
import '../../../domain/usecases/montar_situacao.dart';
import '../../../shared/format.dart';
import '../../../domain/entities/usuario.dart';
import '../../../shared/seletor_imagem.dart';
import '../participante_controller.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../widgets/pendencia_card.dart';
import 'participante_inicio_screen.dart';
import '../../../shared/layout/tela_larga.dart';

/// P2 · Participante · Meu time
class MeuTimeScreen extends StatelessWidget {
  const MeuTimeScreen({super.key});

  @override
  Widget build(BuildContext context) => ComParticipante(
    builder: (context, p) {
      final t = p.time;
      final proximo = t.proximoJogo;
      final nomes = {for (final l in t.elenco) l.pessoa.id: l.pessoa.nome};
      final subtitulo = proximo == null
          ? 'Sem jogo marcado'
          : 'Próximo: ${proximo.rodada != null ? 'Rodada ${proximo.rodada} · ' : ''}'
                '${dataHoraJogo(proximo.inicio)}';
      final contagens = Column(
        children: [
          _Contagem('Suspensos', t.contar(SituacaoAtleta.suspenso), AppColors.vermelho),
          _Contagem('Impedidos por pendência', t.contar(SituacaoAtleta.impedido), AppColors.vermelho),
          _Contagem('Pendurados', t.contar(SituacaoAtleta.pendurado), AppColors.amareloEscuro),
          if (p.papel.veTime)
            _Contagem(
              'Com pendência a pagar',
              t.contar(SituacaoAtleta.pendencia),
              AppColors.amareloEscuro,
            ),
        ],
      );
      final dirigente = p.papel == Papel.dirigente;
      final elenco = Column(
        children: [
          if (dirigente)
            const Padding(
              padding: EdgeInsets.fromLTRB(AppSpacing.md, 8, AppSpacing.md, 4),
              child: Text(
                'Toque no atleta para mudar o nome ou o número da camisa.',
                style: AppTextStyles.pequeno,
              ),
            ),
          for (final l in t.elenco)
            _LinhaAtleta(
              l,
              onEditar: dirigente && l.pessoa.funcao == Funcao.atleta
                  ? () => _editarAtleta(context, l.pessoa, [for (final x in t.elenco) x.pessoa])
                  : null,
            ),
        ],
      );

      if (TelaLarga.de(context)) {
        return PaginaLarga(
          titulo: t.time.nome,
          subtitulo: subtitulo,
          acao: Escudo(t.time, tamanho: 72),
          topo: [if (p.papel == Papel.dirigente) const _TrocarEscudo()],
          principal: [
            BlocoLargo(titulo: 'Elenco · ${t.elenco.length} pessoas', child: elenco),
          ],
          lateral: [
            BlocoLargo(titulo: 'Antes da rodada', child: contagens),
            if (p.papel.veTime)
              BlocoLargo(
                titulo: 'Pendências do time',
                child: t.pendenciasDoTime.isEmpty
                    ? const Text('Nenhuma pendência.', style: AppTextStyles.corpo)
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final x in t.pendenciasDoTime)
                            PendenciaCard(x, nome: nomes[x.pessoaId] ?? x.pessoaId),
                        ],
                      ),
              ),
          ],
        );
      }

      return ListView(
        padding: TelaLarga.margens(context),
        children: [
          Row(
            children: [
              Escudo(t.time, tamanho: 56),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.time.nome, style: AppTextStyles.tituloTela.copyWith(fontSize: 24)),
                    Text(subtitulo, style: AppTextStyles.subtitulo),
                  ],
                ),
              ),
            ],
          ),
          if (p.papel == Papel.dirigente) const _TrocarEscudo(),
          const TituloSecao('Antes da rodada'),
          Cartao(child: contagens),
          if (p.papel.veTime && t.pendenciasDoTime.isNotEmpty) ...[
            const TituloSecao('Pendências do time'),
            for (final x in t.pendenciasDoTime)
              PendenciaCard(x, nome: nomes[x.pessoaId] ?? x.pessoaId),
          ],
          const TituloSecao('Elenco'),
          Cartao(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: elenco,
          ),
        ],
      );
    },
  );
}

class _Contagem extends StatelessWidget {
  final String rotulo;
  final int n;
  final Color cor;
  const _Contagem(this.rotulo, this.n, this.cor);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Expanded(child: Text(rotulo, style: AppTextStyles.corpo)),
        Text('$n', style: AppTextStyles.nome.copyWith(color: n == 0 ? AppColors.dica : cor)),
      ],
    ),
  );
}

/// Componente "Lista/Atleta do time" do Figma.
class _LinhaAtleta extends StatelessWidget {
  final LinhaElenco l;

  /// Dirigente: toque no atleta para mudar nome e número.
  final VoidCallback? onEditar;
  const _LinhaAtleta(this.l, {this.onEditar});

  @override
  Widget build(BuildContext context) {
    final (rotulo, cor, fundo) = switch (l.situacao) {
      SituacaoAtleta.liberado => ('Liberado', AppColors.verde, AppColors.verdeSuave),
      SituacaoAtleta.pendurado => ('Pendurado', AppColors.amareloEscuro, AppColors.amareloSuave),
      SituacaoAtleta.pendencia => ('Pendência', AppColors.amareloEscuro, AppColors.amareloSuave),
      SituacaoAtleta.impedido => ('Impedido', AppColors.vermelho, AppColors.vermelhoSuave),
      SituacaoAtleta.suspenso => ('Suspenso', AppColors.vermelho, AppColors.vermelhoSuave),
    };
    final x = l.pessoa;
    final papel = [
      if (x.funcao == Funcao.tecnico) 'Técnico',
      if (x.posicao case final pos?) pos.rotulo,
      if (x.dirigente) 'Dirigente',
      if (l.detalhe != null && l.situacao != SituacaoAtleta.liberado) l.detalhe!,
    ].join(' · ');

    return InkWell(
      onTap: onEditar,
      child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8),
      child: Row(
        children: [
          if (onEditar == null)
            SizedBox(
              width: 32,
              child: Text(x.numero == null ? '' : '${x.numero}', style: AppTextStyles.rotulo),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.sm),
              child: Semantics(
                button: true,
                label: 'Editar ${x.nome}',
                excludeSemantics: true,
                child: InkWell(
                  onTap: onEditar,
                  borderRadius: AppRadius.botao,
                  child: Container(
                    width: 44,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.linha),
                      borderRadius: AppRadius.botao,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(x.numero == null ? '–' : '${x.numero}', style: AppTextStyles.rotulo),
                        const Icon(Icons.edit_rounded, size: 12, color: AppColors.dica),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(x.nome.toUpperCase(), style: AppTextStyles.nome.copyWith(fontSize: 12)),
                if (papel.isNotEmpty) Text(papel, style: AppTextStyles.pequeno),
              ],
            ),
          ),
          Etiqueta(rotulo, cor: cor, fundo: fundo),
        ],
      ),
      ),
    );
  }
}

/// O dirigente troca o escudo do time pelo do celular (galeria ou arquivos).
class _TrocarEscudo extends StatefulWidget {
  const _TrocarEscudo();

  @override
  State<_TrocarEscudo> createState() => _TrocarEscudoState();
}

class _TrocarEscudoState extends State<_TrocarEscudo> {
  bool _gravando = false;

  Future<void> _trocar() async {
    final seletor = context.read<SeletorImagem>();
    final controller = context.read<ParticipanteController>();
    final avisos = ScaffoldMessenger.of(context);
    setState(() => _gravando = true);
    try {
      final imagem = await seletor.escolherEscudo();
      if (imagem == null) return;
      await controller.trocarEscudo(imagem);
      avisos.showSnackBar(const SnackBar(content: Text('Escudo do time atualizado.')));
    } on ImagemGrandeDemais {
      avisos.showSnackBar(
        const SnackBar(content: Text('A imagem ficou pesada demais. Tente um escudo mais simples.')),
      );
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('Não foi possível trocar o escudo.')));
    } finally {
      if (mounted) setState(() => _gravando = false);
    }
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: _gravando ? null : _trocar,
      icon: const Icon(Icons.image_outlined, color: AppColors.verde),
      label: Text(_gravando ? 'Enviando…' : 'Trocar escudo do time'),
    ),
  );
}

/// Dirigente: novo número da camisa (1 a 99, sem repetir no time; art. 47).
/// O dirigente muda o nome e o número da camisa de um atleta do time.
Future<void> _editarAtleta(BuildContext context, Pessoa atleta, List<Pessoa> elenco) async {
  final controller = context.read<ParticipanteController>();
  final avisos = ScaffoldMessenger.of(context);
  final usados = {
    for (final x in elenco)
      if (x.id != atleta.id && x.numero != null && x.funcao == Funcao.atleta) x.numero!: x.nome,
  };
  final nome = TextEditingController(text: atleta.nome);
  final campo = TextEditingController(text: atleta.numero?.toString() ?? '');
  final novo = await showDialog<(String, int)>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final n = int.tryParse(campo.text.trim());
        final erro = campo.text.trim().isEmpty
            ? null
            : n == null || n < 1 || n > 99
            ? 'Use um número de 1 a 99.'
            : usados[n] != null
            ? 'O $n já é de ${usados[n]}.'
            : null;
        final nomeNovo = nome.text.trim();
        final valido = n != null &&
            erro == null &&
            nomeNovo.isNotEmpty &&
            nomeNovo.length <= 60 &&
            (n != atleta.numero || nomeNovo != atleta.nome);
        return AlertDialog(
          title: Text('Editar ${atleta.nome}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const ValueKey('dirigente-nome'),
                controller: nome,
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: 'Nome',
                  helperText: 'Como aparece na súmula e no elenco.',
                  errorText: nomeNovo.isEmpty ? 'Informe o nome.' : null,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              TextField(
                key: const ValueKey('dirigente-numero'),
                controller: campo,
                keyboardType: TextInputType.number,
                maxLength: 2,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) {
                  if (valido) Navigator.pop(c, (nomeNovo, n));
                },
                decoration: InputDecoration(
                  labelText: 'Número da camisa',
                  helperText: 'De 1 a 99, sem repetir no time.',
                  errorText: erro,
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            FilledButton(
              onPressed: valido ? () => Navigator.pop(c, (nomeNovo, n)) : null,
              child: const Text('Salvar'),
            ),
          ],
        );
      },
    ),
  );
  if (novo == null) return;
  try {
    await controller.editarAtleta(atleta.id, nome: novo.$1, numero: novo.$2);
    avisos.showSnackBar(SnackBar(content: Text('${novo.$1} atualizado: número ${novo.$2}.')));
  } catch (_) {
    avisos.showSnackBar(const SnackBar(content: Text('Não foi possível salvar.')));
  }
}
