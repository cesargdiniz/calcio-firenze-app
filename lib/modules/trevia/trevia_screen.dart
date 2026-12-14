import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/trevia_repository.dart';
import '../../domain/usecases/ferramentas_trevia.dart';
import '../../shared/layout/tela_larga.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_text_styles.dart';
import '../../shared/widgets/escudo.dart';
import '../../shared/widgets/jogos_ao_vivo.dart';
import '../campeoes/campeoes_controller.dart';
import '../categoria/categoria_controller.dart';
import '../participante/participante_controller.dart';
import '../torcedor/torcedor_controller.dart';
import 'trevia_controller.dart';

const apresentacaoTrevia =
    'Eu sou a Trev.ia, a inteligência artificial do Calcio Firenze. Conheço tudo do Calcio Firenze '
    'e posso te ajudar com qualquer dúvida sobre o campeonato. Trago informações do seu próximo '
    'adversário, destaques do time, classificação, cartões e muito mais!';

/// As três primeiras o app responde sozinho, na hora ([FerramentasTrevia.atalho]).
const _sugestoes = [
  FerramentasTrevia.atalhoProximoAdversario,
  FerramentasTrevia.atalhoSuspensos,
  FerramentasTrevia.atalhoTabela,
  'Quantos amarelos suspendem?',
];

/// Abre a Trev.ia: tela cheia no celular, painel à direita no computador.
Future<void> abrirTrevia(BuildContext context, String perfil) {
  if (TelaLarga.menuLateral(context)) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Fechar a Trev.ia',
      barrierColor: const Color(0x22000000),
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, _, _) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: AppColors.cartao,
          elevation: 8,
          child: SizedBox(width: 400, height: double.infinity, child: ConversaTrevia(perfil: perfil, emPainel: true)),
        ),
      ),
      transitionBuilder: (_, anim, _, filho) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
        child: filho,
      ),
    );
  }
  return Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(builder: (_) => Scaffold(body: SafeArea(child: ConversaTrevia(perfil: perfil)))),
  );
}

/// Símbolo da Trev.ia: apito num círculo verde.
class SimboloTrevia extends StatelessWidget {
  final double tamanho;
  const SimboloTrevia({super.key, this.tamanho = 40});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: tamanho,
      height: tamanho,
      decoration: const BoxDecoration(color: AppColors.verde, shape: BoxShape.circle),
      child: Icon(Icons.sports, color: Colors.white, size: tamanho * 0.55),
    ),
  );
}

/// A conversa (mesmo conteúdo na tela cheia e no painel).
class ConversaTrevia extends StatefulWidget {
  final String perfil;
  final bool emPainel;
  const ConversaTrevia({super.key, required this.perfil, this.emPainel = false});

  @override
  State<ConversaTrevia> createState() => _ConversaTreviaState();
}

class _ConversaTreviaState extends State<ConversaTrevia> {
  final _campo = TextEditingController();
  final _rolagem = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<TreviaController>().aquecer();
  }

  @override
  void dispose() {
    _campo.dispose();
    _rolagem.dispose();
    super.dispose();
  }

  ContextoTrevia _contexto() {
    final torcedor = context.read<TorcedorController>().state;
    final participante = context.read<ParticipanteController>().state;
    final categoria = context.read<CategoriaController>().atual;
    return ContextoTrevia(
      temporada: categoria?.temporadaId ?? 'master-2027',
      categoria: categoria?.nome ?? 'Master',
      perfil: widget.perfil,
      painel: torcedor is TorcedorPronto ? torcedor.painel : null,
      eu: participante is ParticipantePronto ? participante.pessoal : null,
      aoVivo: JogosAoVivo.emAndamento(context),
      quem: switch (participante) {
        ParticipantePronto(:final usuario, :final pessoal, :final papel) =>
          QuemPergunta(nome: usuario.nome, time: pessoal.time.nome, papel: papel.rotulo),
        ParticipanteAguardando(:final usuario) => QuemPergunta(nome: usuario.nome),
        ParticipanteSemVinculo(:final sessao) || ParticipanteRecusado(:final sessao) => QuemPergunta(nome: sessao.nome),
        _ => null,
      },
      campeoes: categoria == null ? const [] : context.read<CampeoesController>().state[categoria] ?? const [],
    );
  }

  void _enviar([String? texto]) {
    final t = (texto ?? _campo.text).trim();
    if (t.isEmpty) return;
    _campo.clear();
    // Sugestão tocada: o app tenta responder sozinho, sem IA.
    context.read<TreviaController>().perguntar(t, _contexto(), atalho: texto != null);
  }

  void _rolarParaOFim() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_rolagem.hasClients) {
      _rolagem.animateTo(_rolagem.position.maxScrollExtent, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  });

  @override
  Widget build(BuildContext context) {
    final categoria = context.watch<CategoriaController>().atual?.nome ?? 'Master';
    return ColoredBox(
      color: AppColors.fundo,
      child: Column(
        children: [
          _Cabecalho(categoria: categoria, emPainel: widget.emPainel),
          Expanded(
            child: BlocConsumer<TreviaController, EstadoTrevia>(
              listener: (_, _) => _rolarParaOFim(),
              builder: (context, estado) => ListView(
                controller: _rolagem,
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  const _Fala(doTrevia: true, texto: apresentacaoTrevia),
                  if (estado.mensagens.isEmpty) ...[
                    const SizedBox(height: AppSpacing.lg),
                    const Text('Experimente perguntar', style: AppTextStyles.rotulo),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [for (final s in _sugestoes) _Sugestao(s, () => _enviar(s))],
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    const _AvisoPrivacidade(),
                  ],
                  for (final m in estado.mensagens) ...[
                    const SizedBox(height: AppSpacing.md),
                    _Fala(
                      doTrevia: m.doTrevia,
                      texto: m.texto,
                      erro: m.erro,
                      cartao: m.cartao,
                      artigos: m.artigos,
                    ),
                  ],
                  if (estado.pensando && !estado.escrevendo) ...[
                    const SizedBox(height: AppSpacing.md),
                    _Pensando(estado.fazendo),
                  ],
                ],
              ),
            ),
          ),
          _Entrada(campo: _campo, enviar: _enviar),
        ],
      ),
    );
  }
}

class _Cabecalho extends StatelessWidget {
  final String categoria;
  final bool emPainel;
  const _Cabecalho({required this.categoria, required this.emPainel});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(AppSpacing.sm, AppSpacing.md, AppSpacing.md, AppSpacing.md),
    decoration: const BoxDecoration(
      color: AppColors.cartao,
      border: Border(bottom: BorderSide(color: AppColors.linha)),
    ),
    child: Row(
      children: [
        if (!emPainel)
          IconButton(
            tooltip: 'Voltar',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        if (emPainel) const SizedBox(width: AppSpacing.sm),
        const SimboloTrevia(),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text('Trev.ia', style: AppTextStyles.nome.copyWith(fontSize: 18))),
              Text('IA do Calcio Firenze · $categoria', style: AppTextStyles.corpo.copyWith(fontSize: 12)),
            ],
          ),
        ),
        if (emPainel)
          IconButton(
            tooltip: 'Fechar a Trev.ia',
            icon: const Icon(Icons.close_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
      ],
    ),
  );
}

class _Fala extends StatelessWidget {
  final bool doTrevia;
  final String texto;
  final bool erro;
  final CartaoProximoJogo? cartao;
  final List<String> artigos;
  const _Fala({required this.doTrevia, required this.texto, this.erro = false, this.cartao, this.artigos = const []});

  @override
  Widget build(BuildContext context) {
    if (!doTrevia) {
      return Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
            decoration: const BoxDecoration(
              color: AppColors.verde,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(4),
              ),
            ),
            child: Text(texto, style: const TextStyle(fontFamily: 'OpenSans', fontSize: 15, color: Colors.white)),
          ),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SimboloTrevia(tamanho: 28),
        const SizedBox(width: AppSpacing.sm),
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: erro ? AppColors.amareloSuave : AppColors.cartao,
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomRight: Radius.circular(18),
                      bottomLeft: Radius.circular(4),
                    ),
                    boxShadow: const [BoxShadow(color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                  child: SelectableText(
                    texto,
                    style: const TextStyle(fontFamily: 'OpenSans', fontSize: 15, height: 1.45, color: AppColors.tinta),
                  ),
                ),
                if (cartao != null) ...[const SizedBox(height: AppSpacing.sm), _CartaoJogo(cartao!)],
                if (artigos.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final a in artigos)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: const BoxDecoration(color: AppColors.cinzaSuave, borderRadius: AppRadius.chip),
                          child: Text(
                            'Regulamento · art. $a',
                            style: const TextStyle(fontFamily: 'OpenSans', fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF4A4B45)),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _CartaoJogo extends StatelessWidget {
  final CartaoProximoJogo c;
  const _CartaoJogo(this.c);

  @override
  Widget build(BuildContext context) {
    Widget numero(String rotulo, String valor) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rotulo, style: AppTextStyles.corpo.copyWith(fontSize: 11)),
          Text(valor, style: AppTextStyles.nome.copyWith(fontSize: 15)),
        ],
      ),
    );
    return Material(
      color: AppColors.cartao,
      borderRadius: AppRadius.cartao,
      child: InkWell(
        borderRadius: AppRadius.cartao,
        onTap: () {
          final rotas = GoRouter.of(context);
          Navigator.of(context).maybePop();
          rotas.go('/torcedor/jogos/${c.partidaId}');
        },
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.quando, style: const TextStyle(fontFamily: 'OpenSans', fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF4F6B1A))),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Escudo(c.mandante, tamanho: 32),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(c.mandante.nome, style: AppTextStyles.nome.copyWith(fontSize: 14))),
                  const Text('x', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w800, color: AppColors.texto2)),
                  Expanded(
                    child: Text(c.visitante.nome, textAlign: TextAlign.right, style: AppTextStyles.nome.copyWith(fontSize: 14)),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Escudo(c.visitante, tamanho: 32),
                ],
              ),
              const Divider(height: AppSpacing.xl, color: AppColors.linha),
              Row(
                children: [
                  numero('${c.adversario} na tabela', c.posicaoAdversario),
                  numero('Suspensos deles', c.suspensosAdversario == 0 ? 'Nenhum' : '${c.suspensosAdversario}'),
                  numero('Pendurados', '${c.penduradosAdversario}'),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text('Ver jogo', style: TextStyle(fontFamily: 'OpenSans', fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF006B33))),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sugestao extends StatelessWidget {
  final String texto;
  final VoidCallback aoTocar;
  const _Sugestao(this.texto, this.aoTocar);

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: aoTocar,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size(0, 44),
      foregroundColor: const Color(0xFF006B33),
      backgroundColor: AppColors.cartao,
      side: const BorderSide(color: AppColors.verde, width: 1.5),
      shape: const StadiumBorder(),
      textStyle: const TextStyle(fontFamily: 'OpenSans', fontSize: 14, fontWeight: FontWeight.w600),
    ),
    child: Text(texto),
  );
}

class _AvisoPrivacidade extends StatelessWidget {
  const _AvisoPrivacidade();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: BoxDecoration(color: AppColors.cinzaSuave, borderRadius: BorderRadius.circular(12)),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline_rounded, size: 16, color: Color(0xFF4A4B45)),
        SizedBox(width: AppSpacing.sm),
        Expanded(
          child: Text(
            'A Trev.ia responde com os dados oficiais do campeonato e pode errar. Não envie dados pessoais: '
            'as conversas podem ser usadas pelo Google para melhorar a IA.',
            style: TextStyle(fontFamily: 'OpenSans', fontSize: 12, height: 1.45, color: Color(0xFF4A4B45)),
          ),
        ),
      ],
    ),
  );
}

class _Pensando extends StatelessWidget {
  final String? fazendo;
  const _Pensando(this.fazendo);

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    label: 'Trev.ia está ${fazendo ?? 'pensando'}',
    child: Row(
      children: [
        const SizedBox(width: 36),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg, vertical: AppSpacing.md),
          decoration: BoxDecoration(color: AppColors.cartao, borderRadius: BorderRadius.circular(18)),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Ponto(Color(0xFF75766F)),
              SizedBox(width: 5),
              _Ponto(Color(0xFFA5A69F)),
              SizedBox(width: 5),
              _Ponto(Color(0xFFC9CAC3)),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(fazendo ?? 'pensando…', style: AppTextStyles.corpo.copyWith(fontSize: 12)),
      ],
    ),
  );
}

class _Ponto extends StatelessWidget {
  final Color cor;
  const _Ponto(this.cor);

  @override
  Widget build(BuildContext context) =>
      Container(width: 7, height: 7, decoration: BoxDecoration(color: cor, shape: BoxShape.circle));
}

class _Entrada extends StatelessWidget {
  final TextEditingController campo;
  final void Function([String? texto]) enviar;
  const _Entrada({required this.campo, required this.enviar});

  @override
  Widget build(BuildContext context) {
    final pensando = context.select<TreviaController, bool>((c) => c.state.pensando);
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.md),
      decoration: const BoxDecoration(
        color: AppColors.cartao,
        border: Border(top: BorderSide(color: AppColors.linha)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: campo,
              maxLength: 1000,
              minLines: 1,
              maxLines: 4,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => enviar(),
              decoration: InputDecoration(
                hintText: 'Pergunte sobre o campeonato…',
                counterText: '',
                filled: true,
                fillColor: AppColors.fundo,
                contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Color(0xFFC9CAC3))),
                enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: const BorderSide(color: Color(0xFFC9CAC3))),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          IconButton.filled(
            tooltip: 'Enviar',
            onPressed: pensando ? null : enviar,
            style: IconButton.styleFrom(backgroundColor: AppColors.verde, minimumSize: const Size(48, 48)),
            icon: const Icon(Icons.arrow_upward_rounded, color: Colors.white),
          ),
        ],
      ),
    );
  }
}
