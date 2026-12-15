import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/campeoes.dart';
import '../../../domain/entities/etapa.dart';
import '../../../domain/entities/temporada.dart';
import '../../../domain/usecases/ficha_do_jogador.dart';
import '../../../domain/usecases/montar_painel.dart';
import '../../../shared/format.dart';
import '../../../shared/layout/folha.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../../campeoes/atleta_campeao.dart';
import '../../campeoes/campeoes_controller.dart';

/// Abre a ficha do atleta: no celular, folha que sobe de baixo; no
/// computador, painel à direita.
Future<void> abrirJogador(BuildContext context, Painel painel, String pessoaId) async {
  final ficha = fichaDoJogador(painel, pessoaId);
  if (ficha == null) return;
  await abrirFolha<void>(context, (_) => FichaJogador(painel: painel, ficha: ficha));
}

/// Ficha pública do atleta: números, situação e os jogos em que apareceu.
class FichaJogador extends StatelessWidget {
  final Painel painel;
  final FichaDoJogador ficha;
  const FichaJogador({super.key, required this.painel, required this.ficha});

  @override
  Widget build(BuildContext context) {
    final p = ficha.pessoa;
    final papel = [
      if (p.funcao == Funcao.tecnico) 'Técnico' else p.posicao?.rotulo ?? 'Linha',
      if (p.dirigente) 'Dirigente',
    ].join(' · ');
    final (rotulo, cor, fundo) = switch (ficha.situacao) {
      SituacaoPublica.liberado => ('Liberado', AppColors.verde, AppColors.verdeSuave),
      SituacaoPublica.pendurado => ('Pendurado', AppColors.amareloEscuro, AppColors.amareloSuave),
      SituacaoPublica.suspenso => ('Suspenso', AppColors.vermelho, AppColors.vermelhoSuave),
    };
    // Títulos dele nos elencos campeões ligados a este atleta.
    final campeoes = context.watch<CampeoesController?>()?.state;
    final titulos = campeoes == null
        ? const <TituloDoAtleta>[]
        : titulosDoAtleta(campeoes, AtletaAtual(painel.categoria, p.id));
    final turnos = [
      for (final t in const [1, 2])
        if (!ficha.porTurno[t]!.vazio || t == 1) t,
    ];

    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(AppSpacing.lg, 0, AppSpacing.lg, AppSpacing.xl),
      children: [
        Row(
          children: [
            _Camisa(p.numero),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.nome, style: AppTextStyles.tituloSecao.copyWith(fontSize: 22)),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Escudo(ficha.time, tamanho: 20),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '${ficha.time.nome} · $papel',
                          style: AppTextStyles.pequeno,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Etiqueta(rotulo, cor: cor, fundo: fundo),
            if (ficha.detalheSituacao != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Expanded(child: Text(ficha.detalheSituacao!, style: AppTextStyles.pequeno)),
            ],
          ],
        ),
        if (titulos.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          TitulosDoAtleta(titulos),
        ],
        const SizedBox(height: AppSpacing.lg),
        _Quadro(titulo: 'Temporada', n: ficha.temporada),
        for (final t in turnos) ...[
          const SizedBox(height: AppSpacing.sm),
          _Quadro(titulo: '$tº turno', n: ficha.porTurno[t]!, pequeno: true),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Jogos com gol, cartão ou destaque', style: AppTextStyles.rotulo),
        const SizedBox(height: AppSpacing.sm),
        if (ficha.lances.isEmpty)
          Text(
            p.funcao == Funcao.tecnico
                ? 'Nenhum cartão até agora.'
                : 'Ainda sem gols, cartões ou escolha como melhor da partida.',
            style: AppTextStyles.corpo,
          )
        else
          for (final l in ficha.lances) _Lance(painel: painel, lance: l, timeId: p.timeId),
        const SizedBox(height: AppSpacing.md),
        Text(
          'Só contam os lances lançados na súmula. A súmula não registra quem entrou em campo, '
          'por isso não há contagem de jogos disputados.',
          style: AppTextStyles.pequeno.copyWith(color: AppColors.texto2),
        ),
      ],
    );
  }
}

class _Camisa extends StatelessWidget {
  final int? numero;
  const _Camisa(this.numero);

  @override
  Widget build(BuildContext context) => Container(
    width: 56,
    height: 56,
    alignment: Alignment.center,
    decoration: const BoxDecoration(color: AppColors.verdeSuave, shape: BoxShape.circle),
    child: Text(
      numero?.toString() ?? '–',
      style: AppTextStyles.tituloSecao.copyWith(fontSize: 22, color: AppColors.verde),
    ),
  );
}

/// Gols, gols contra, cartões e melhor da partida lado a lado.
class _Quadro extends StatelessWidget {
  final String titulo;
  final NumerosDoJogador n;
  final bool pequeno;
  const _Quadro({required this.titulo, required this.n, this.pequeno = false});

  @override
  Widget build(BuildContext context) {
    final itens = [
      (Icons.sports_soccer, AppColors.verde, n.gols, n.gols == 1 ? 'gol' : 'gols'),
      (Icons.style_rounded, AppColors.amarelo, n.amarelos, n.amarelos == 1 ? 'amarelo' : 'amarelos'),
      (Icons.style_rounded, AppColors.vermelho, n.vermelhos, n.vermelhos == 1 ? 'vermelho' : 'vermelhos'),
      (Icons.star_rounded, AppColors.amarelo, n.melhorDaPartida, 'melhor'),
      if (n.golsContra > 0) (Icons.sports_soccer, AppColors.vermelho, n.golsContra, 'contra'),
    ];
    return Cartao(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: pequeno ? 8 : 12),
      child: Semantics(
        label: '$titulo: ${[for (final (_, _, v, r) in itens) '$v $r'].join(', ')}',
        excludeSemantics: true,
        child: Row(
          children: [
            SizedBox(width: 72, child: Text(titulo, style: AppTextStyles.pequeno)),
            for (final (icone, cor, valor, rotulo) in itens)
              Expanded(
                child: Column(
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icone, size: pequeno ? 14 : 16, color: cor),
                        const SizedBox(width: 3),
                        Text(
                          '$valor',
                          style: AppTextStyles.nome.copyWith(
                            fontSize: pequeno ? 14 : 18,
                            color: valor == 0 ? AppColors.dica : AppColors.tinta,
                          ),
                        ),
                      ],
                    ),
                    Text(rotulo, style: AppTextStyles.pequeno.copyWith(fontSize: 10)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Um jogo da ficha: etapa, placar e o que o atleta fez. Abre o jogo.
class _Lance extends StatelessWidget {
  final Painel painel;
  final LanceDoJogador lance;
  final String timeId;
  const _Lance({required this.painel, required this.lance, required this.timeId});

  @override
  Widget build(BuildContext context) {
    final p = lance.partida;
    final s = p.sumula!;
    final m = painel.time(p.mandanteId);
    final v = painel.time(p.visitanteId);
    final n = lance.numeros;
    final feitos = [
      if (n.gols > 0) n.gols == 1 ? '1 gol' : '${n.gols} gols',
      if (n.golsContra > 0) n.golsContra == 1 ? '1 gol contra' : '${n.golsContra} gols contra',
      if (n.amarelos > 0) n.amarelos == 1 ? 'amarelo' : '${n.amarelos} amarelos',
      if (n.vermelhos > 0) 'vermelho',
      if (n.melhorDaPartida > 0) 'melhor da partida',
    ].join(' · ');
    return Cartao(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
      onTap: () {
        Navigator.of(context).maybePop();
        context.go('/torcedor/jogos/${p.id}');
      },
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${Etapa.de(p).rotulo} · ${dataCurta(p.inicio)}',
                  style: AppTextStyles.pequeno,
                ),
                const SizedBox(height: 2),
                Text(
                  '${m.sigla} ${s.golsMandante} x ${s.golsVisitante} ${v.sigla}',
                  style: AppTextStyles.nome.copyWith(fontSize: 14),
                ),
                Text(feitos, style: AppTextStyles.corpo.copyWith(color: AppColors.verde)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
        ],
      ),
    );
  }
}

/// Linha do elenco na tela do time: número, nome, goleiro/dirigente e um
/// resumo dos números na temporada. Toque abre a ficha.
class LinhaElencoPublico extends StatelessWidget {
  final Painel painel;
  final Pessoa pessoa;
  const LinhaElencoPublico({super.key, required this.painel, required this.pessoa});

  @override
  Widget build(BuildContext context) {
    final ficha = fichaDoJogador(painel, pessoa.id);
    final n = ficha?.temporada ?? const NumerosDoJogador();
    final papel = [
      if (pessoa.funcao == Funcao.tecnico) 'Técnico',
      if (pessoa.posicao case final x?) x.rotulo,
      if (pessoa.dirigente) 'Dirigente',
    ].join(' · ');
    final resumo = [
      if (n.gols > 0) (Icons.sports_soccer, AppColors.verde, n.gols),
      if (n.amarelos > 0) (Icons.style_rounded, AppColors.amarelo, n.amarelos),
      if (n.vermelhos > 0) (Icons.style_rounded, AppColors.vermelho, n.vermelhos),
      if (n.melhorDaPartida > 0) (Icons.star_rounded, AppColors.amarelo, n.melhorDaPartida),
    ];
    final suspenso = ficha?.situacao == SituacaoPublica.suspenso;
    return InkWell(
      onTap: () => abrirJogador(context, painel, pessoa.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 32,
              child: Text(pessoa.numero?.toString() ?? '', style: AppTextStyles.rotulo),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(pessoa.nome.toUpperCase(), style: AppTextStyles.nome.copyWith(fontSize: 12)),
                  if (papel.isNotEmpty || suspenso)
                    Text(
                      [papel, if (suspenso) 'Suspenso'].where((x) => x.isNotEmpty).join(' · '),
                      style: AppTextStyles.pequeno.copyWith(
                        color: suspenso ? AppColors.vermelho : null,
                      ),
                    ),
                ],
              ),
            ),
            for (final (icone, cor, valor) in resumo) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(icone, size: 14, color: cor),
              const SizedBox(width: 2),
              Text('$valor', style: AppTextStyles.rotulo),
            ],
            const SizedBox(width: AppSpacing.xs),
            const Icon(Icons.chevron_right_rounded, color: AppColors.dica, size: 20),
          ],
        ),
      ),
    );
  }
}

/// Elenco do time na tela do time.
class ElencoPublico extends StatelessWidget {
  final Painel painel;
  final String timeId;
  const ElencoPublico({super.key, required this.painel, required this.timeId});

  @override
  Widget build(BuildContext context) {
    final elenco = elencoPublico(painel, timeId);
    if (elenco.isEmpty) {
      return const Text('O elenco aparece quando a Organização cadastrar os atletas.', style: AppTextStyles.corpo);
    }
    return Cartao(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Column(
        children: [
          for (final (i, p) in elenco.indexed) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.linha),
            LinhaElencoPublico(painel: painel, pessoa: p),
          ],
        ],
      ),
    );
  }
}
