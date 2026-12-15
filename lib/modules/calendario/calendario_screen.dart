import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/repositories/calendario_repository.dart';
import '../../domain/repositories/temporada_repository.dart';
import '../../domain/entities/categoria.dart';
import '../../domain/usecases/calendario_geral.dart';
import '../../domain/usecases/calendario_oficial.dart';
import '../../domain/usecases/gerar_calendario.dart';
import '../../domain/usecases/verificar_calendario.dart';
import '../../shared/format.dart';
import '../../shared/pdf/saida_pdf.dart';
import '../../shared/layout/tela_larga.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_text_styles.dart';
import '../../shared/widgets/basicos.dart';
import '../../shared/widgets/escudo.dart';
import 'calendario_controller.dart';
import 'consistencia_calendario.dart';

const _meses = [
  'Janeiro', 'Fevereiro', 'Março', 'Abril', 'Maio', 'Junho', //
  'Julho', 'Agosto', 'Setembro', 'Outubro', 'Novembro', 'Dezembro',
];

/// Cor de cada competição nas etiquetas do calendário.
Color corDa(Competicao c) => switch (c) {
  Competicao.master => AppColors.verde,
  Competicao.superMaster => AppColors.amareloEscuro,
  Competicao.livre => const Color(0xFF1B5CC1),
  Competicao.copaMaster => const Color(0xFF6A3FA0),
};

/// Calendário completo do Calcio: todas as categorias e a Copa, com filtro.
class CalendarioScreen extends StatelessWidget {
  /// Para onde volta se a tela foi aberta direto.
  final String voltarPara;

  /// Gestão (superconta): arrastar as etiquetas muda os jogos de dia.
  final bool editavel;
  const CalendarioScreen({super.key, this.voltarPara = '/torcedor/jogos', this.editavel = false});

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (c) => CalendarioController(c.read<TemporadaRepository>())..iniciar(),
    child: Scaffold(
      body: SafeArea(
        child: BlocBuilder<CalendarioController, CalendarioStatus>(
          builder: (context, s) => switch (s) {
            CalendarioCarregando() => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: BotaoVoltar(rotulo: 'Voltar', rota: voltarPara),
                ),
                const Expanded(
                  child: Center(child: CircularProgressIndicator(color: AppColors.verde)),
                ),
              ],
            ),
            CalendarioPronto(:final jogos) => editavel
                ? _CalendarioLargo(
                    jogos: jogos,
                    filtro: null,
                    onFiltro: (_) {},
                    voltarPara: voltarPara,
                    editavel: true,
                  )
                : _Calendario(jogos: jogos, voltarPara: voltarPara),
          },
        ),
      ),
    ),
  );
}

class _Calendario extends StatefulWidget {
  final List<JogoDoCalendario> jogos;
  final String voltarPara;
  const _Calendario({required this.jogos, required this.voltarPara});

  @override
  State<_Calendario> createState() => _CalendarioState();
}

class _CalendarioState extends State<_Calendario> {
  /// Nulo: todas as competições.
  Competicao? _filtro;

  /// Mostrar também os jogos que já passaram.
  bool _anteriores = false;

  @override
  Widget build(BuildContext context) {
    if (TelaLarga.de(context)) {
      return _CalendarioLargo(
        jogos: widget.jogos,
        filtro: _filtro,
        onFiltro: (c) => setState(() => _filtro = c),
        voltarPara: widget.voltarPara,
      );
    }
    final hoje = DateTime.now();
    final inicioHoje = DateTime(hoje.year, hoje.month, hoje.day);
    final daCompeticao = [
      for (final j in widget.jogos)
        if (_filtro == null || j.competicao == _filtro) j,
    ];
    final passados = daCompeticao.where((j) => j.inicio.isBefore(inicioHoje)).length;
    final jogos = _anteriores
        ? daCompeticao
        : daCompeticao.where((j) => !j.inicio.isBefore(inicioHoje)).toList();

    // Lista plana: mês, dia e jogos, para montar só o que aparece na tela.
    final linhas = <Widget>[];
    DateTime? dia;
    for (final j in jogos) {
      final d = DateTime(j.inicio.year, j.inicio.month, j.inicio.day);
      if (dia == null || d.month != dia.month || d.year != dia.year) {
        linhas.add(_Mes('${_meses[d.month - 1]} ${d.year}'));
      }
      if (dia != d) linhas.add(_Dia(dataCurta(d)));
      dia = d;
      linhas.add(_LinhaJogo(j));
    }

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
          sliver: SliverList.list(
            children: [
              BotaoVoltar(rotulo: 'Voltar', rota: widget.voltarPara),
              const CabecalhoTela(
                'Calendário',
                subtitulo: 'Todos os jogos do Calcio Firenze 2027',
              ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => abrirCalendarioPdf(context, widget.jogos),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Baixar calendário anual (PDF)'),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  ChipFiltro('Todas', ativo: _filtro == null, onTap: () => setState(() => _filtro = null)),
                  for (final c in Competicao.values)
                    ChipFiltro(c.nome, ativo: _filtro == c, onTap: () => setState(() => _filtro = c)),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                '${jogos.where((j) => !j.ehDraft).length} jogos'
                '${_anteriores ? '' : ' a partir de hoje'}',
                style: AppTextStyles.pequeno,
              ),
              if (passados > 0)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => setState(() => _anteriores = !_anteriores),
                    child: Text(
                      _anteriores ? 'Esconder jogos que já passaram' : 'Ver também os $passados que já passaram',
                    ),
                  ),
                ),
              if (jogos.isEmpty)
                const ListaVazia(
                  icone: Icons.event_outlined,
                  titulo: 'Nenhum jogo',
                  texto: 'Não há jogos marcados para esta seleção.',
                ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
          sliver: SliverList.builder(itemCount: linhas.length, itemBuilder: (_, i) => linhas[i]),
        ),
      ],
    );
  }
}

class _Mes extends StatelessWidget {
  final String texto;
  const _Mes(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Text(texto, style: AppTextStyles.tituloSecao),
  );
}

class _Dia extends StatelessWidget {
  final String texto;
  const _Dia(this.texto);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
    child: Text(texto.toUpperCase(), style: AppTextStyles.rotulo.copyWith(color: AppColors.dica)),
  );
}

class _LinhaJogo extends StatelessWidget {
  final JogoDoCalendario jogo;
  const _LinhaJogo(this.jogo);

  @override
  Widget build(BuildContext context) {
    final hora = jogo.ehDraft && jogo.inicio.hour == 0 && jogo.inicio.minute == 0
        ? '—'
        : dataHoraJogo(jogo.inicio).split(' · ').last;
    final cor = corDa(jogo.competicao);
    final s = jogo.partida?.sumula;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Cartao(
        child: Row(
          children: [
            SizedBox(width: 48, child: Text(hora, style: AppTextStyles.nome)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: cor.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          jogo.competicao.nome,
                          style: AppTextStyles.pequeno.copyWith(color: cor, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          jogo.etapa,
                          style: AppTextStyles.pequeno,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  if (jogo.ehDraft)
                    Text('Escolha dos elencos', style: AppTextStyles.nome)
                  else if (jogo.aDefinir || jogo.mandante == null || jogo.visitante == null)
                    Text('Confronto a definir', style: AppTextStyles.corpo.copyWith(color: AppColors.dica))
                  else
                    Row(
                      children: [
                        Escudo(jogo.mandante!, tamanho: 20),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            s == null
                                ? '${jogo.mandante!.nome} x ${jogo.visitante!.nome}'
                                : '${jogo.mandante!.nome} ${s.golsMandante} x ${s.golsVisitante} '
                                      '${jogo.visitante!.nome}',
                            style: AppTextStyles.nome,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Escudo(jogo.visitante!, tamanho: 20),
                      ],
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

/// Atalho para o calendário de todas as categorias (fica no topo de Jogos).
class AtalhoCalendario extends StatelessWidget {
  const AtalhoCalendario({super.key});

  @override
  Widget build(BuildContext context) => Cartao(
    onTap: () => context.push('/calendario'),
    child: const Row(
      children: [
        Icon(Icons.calendar_month_rounded, color: AppColors.verde),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Calendário completo', style: AppTextStyles.nome),
              Text('Jogos de todas as categorias e da Copa', style: AppTextStyles.pequeno),
            ],
          ),
        ),
        Icon(Icons.chevron_right_rounded, color: AppColors.dica),
      ],
    ),
  );
}


/// Calendário no computador: dois meses em grade, lado a lado, com o número
/// de jogos de cada competição por dia e os feriados.
class _CalendarioLargo extends StatefulWidget {
  final List<JogoDoCalendario> jogos;
  final Competicao? filtro;
  final ValueChanged<Competicao?> onFiltro;
  final String voltarPara;
  final bool editavel;

  const _CalendarioLargo({
    required this.jogos,
    required this.filtro,
    required this.onFiltro,
    required this.voltarPara,
    this.editavel = false,
  });

  @override
  State<_CalendarioLargo> createState() => _CalendarioLargoState();
}

class _CalendarioLargoState extends State<_CalendarioLargo> {
  static const _ano = 2027;

  /// Primeiro mês do par em exibição (1, 3, 5 ... 11).
  late int _mes = _parInicial();

  /// Passa o mês quando uma etiqueta fica parada sobre a seta.
  Timer? _virar;

  /// Na edição: quatro meses (2 x 2) em vez de dois.
  bool _quatro = false;

  /// Dias com os jogos desmembrados: uma etiqueta por jogo.
  final _desmembrados = <DateTime>{};

  /// Jogos escolhidos para mudar de dia tocando (sem arrastar): o próximo
  /// toque num dia leva os jogos para lá.
  _Arraste? _levando;

  /// Toque num dia: com jogos escolhidos, leva para cá; senão abre o dia.
  Future<void> _tocarDia(DateTime dia, List<JogoDoCalendario> jogos) async {
    final levando = _levando;
    if (levando != null) {
      setState(() => _levando = null);
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      if (!_mesmoDia(levando.dia, dia)) await _mover(levando, dia);
      return;
    }
    if (jogos.isNotEmpty) await _abrirDia(dia, jogos);
  }

  /// Escolhe jogos para levar a outro dia com o próximo toque.
  void _escolherParaLevar(_Arraste a) {
    setState(() => _levando = a);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(hours: 1),
          content: Text(
            'Toque no dia para onde levar ${a.competicao.sigla} '
            '(${a.jogos.length} ${a.jogos.length == 1 ? 'jogo' : 'jogos'} de ${dataCurta(a.dia)}).',
          ),
          action: SnackBarAction(
            label: 'Cancelar',
            onPressed: () => setState(() => _levando = null),
          ),
        ),
      );
  }

  /// Toque num dia com jogos: ver os jogos, escolher quais mudar de dia e
  /// desmembrar ou juntar.
  Future<void> _abrirDia(DateTime dia, List<JogoDoCalendario> jogos) async {
    final separado = _desmembrados.contains(dia);
    final porComp = <Competicao, List<JogoDoCalendario>>{};
    for (final j in jogos) {
      (porComp[j.competicao] ??= []).add(j);
    }
    final escolha = await showDialog<Object>(
      context: context,
      builder: (_) => _JanelaDia(
        dia: dia,
        jogos: jogos,
        porComp: porComp,
        separado: separado,
        conflitos: _conflitos(jogos),
      ),
    );
    if (!mounted) return;
    if (escolha case final _Arraste a) {
      _escolherParaLevar(a);
    } else if (escolha case _NovoHorario(:final jogo, :final inicio)) {
      await _salvarHorario(dia, jogo, inicio);
    } else if (escolha == true) {
      setState(() => separado ? _desmembrados.remove(dia) : _desmembrados.add(dia));
    }
  }

  /// Título dos meses: ocupa o espaço que sobra no celular; no computador,
  /// largura fixa.
  static Widget _ajustar(bool estreito, Widget texto) =>
      estreito ? Expanded(child: texto) : SizedBox(width: 320, child: texto);

  /// Seta abaixo da grade: mostra (ou esconde) os dois meses seguintes.
  /// Arrastando uma etiqueta, parar sobre ela também abre os meses.
  Widget _setaVertical() {
    final rotulo = _quatro ? 'Ver só 2 meses' : 'Ver mais 2 meses';
    final botao = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.outlined(
          tooltip: rotulo,
          onPressed: () => setState(() => _quatro = !_quatro),
          icon: Icon(_quatro ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded),
        ),
        Text(rotulo, style: AppTextStyles.pequeno),
      ],
    );
    return Center(
      child: _quatro
          ? botao
          : DragTarget<_Arraste>(
              onWillAcceptWithDetails: (_) {
                _virar?.cancel();
                _virar = Timer(const Duration(milliseconds: 600), () {
                  if (mounted) setState(() => _quatro = true);
                });
                return false;
              },
              onLeave: (_) => _virar?.cancel(),
              builder: (_, _, _) => botao,
            ),
    );
  }

  /// Volta todos os jogos e datas aos horários oficiais (do código).
  Future<void> _voltarAoOficial() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => _Janela(
        titulo: 'Voltar ao calendário oficial?',
        conteudo: Text(
          'Todos os jogos, de todas as categorias e da Copa, voltam às datas oficiais. '
          'As mudanças de dia feitas aqui são desfeitas. Os confrontos sorteados continuam os '
          'mesmos; jogos com súmula encerrada não mudam.',
          style: AppTextStyles.corpo.copyWith(color: AppColors.texto2),
        ),
        acoes: [
          _BotaoContorno('Cancelar', () => Navigator.pop(c, false)),
          _BotaoPrincipal('Voltar ao oficial', () => Navigator.pop(c, true)),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final repo = context.read<CalendarioRepository>();
    final aviso = ScaffoldMessenger.of(context);
    try {
      for (final c in Categoria.values) {
        final partidas = [
          for (final j in widget.jogos)
            if (j.competicao.categoria == c && j.partida != null) j.partida!,
        ];
        final mudancas = voltarAoOficial(c, partidas);
        if (mudancas.isNotEmpty) await repo.moverPartidas(c.temporadaId, mudancas);
      }
      await repo.salvarAjustes(const {});
      setState(_desmembrados.clear);
      aviso.showSnackBar(const SnackBar(content: Text('Calendário de volta às datas oficiais.')));
    } catch (e) {
      aviso.showSnackBar(SnackBar(content: Text('Não foi possível voltar ao oficial: $e')));
    }
  }

  @override
  void dispose() {
    _virar?.cancel();
    super.dispose();
  }

  /// Filtro próprio no modo de edição (lá a tela não guarda o filtro).
  Competicao? _filtroEdicao;
  Competicao? get _filtro => widget.editavel ? _filtroEdicao : widget.filtro;
  void _filtrar(Competicao? c) =>
      widget.editavel ? setState(() => _filtroEdicao = c) : widget.onFiltro(c);

  /// "SM e L às 19:00." quando dois jogos do dia batem (uma quadra só).
  static String? _conflitos(List<JogoDoCalendario> jogos) {
    final l = [for (final j in jogos) if (!j.ehDraft) j]..sort((a, b) => a.inicio.compareTo(b.inicio));
    final partes = <String>[];
    for (var k = 1; k < l.length; k++) {
      if (l[k].inicio.difference(l[k - 1].inicio) < intervaloMinimoEntreJogos) {
        partes.add(
          l[k].inicio == l[k - 1].inicio
              ? '${l[k - 1].competicao.sigla} e ${l[k].competicao.sigla} às ${_hora(l[k].inicio)}.'
              : '${l[k - 1].competicao.sigla} às ${_hora(l[k - 1].inicio)} e ${l[k].competicao.sigla} às '
                    '${_hora(l[k].inicio)}, com menos de 1 hora entre eles.',
        );
      }
    }
    return partes.isEmpty ? null : partes.join(' ');
  }

  /// Salva só a hora nova de um jogo (no mesmo dia) e oferece desfazer.
  Future<void> _salvarHorario(DateTime dia, JogoDoCalendario jogo, DateTime novo) async {
    if (novo == jogo.inicio) return;
    final repo = context.read<CalendarioRepository>();
    final aviso = ScaffoldMessenger.of(context);
    final antes = jogo.inicio;
    try {
      await _aplicar(repo, {jogo: novo});
      aviso
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${jogo.competicao.sigla} de ${dataCurta(dia)}: ${_hora(antes)} → ${_hora(novo)}.'),
            action: SnackBarAction(label: 'Desfazer', onPressed: () => _aplicar(repo, {jogo: antes})),
          ),
        );
    } catch (e) {
      aviso.showSnackBar(SnackBar(content: Text('Não foi possível mudar o horário: $e')));
    }
  }

  /// Leva os jogos de uma etiqueta para [destino], sem bater com os que já
  /// estão lá, e oferece desfazer.
  Future<void> _mover(_Arraste a, DateTime destino) async {
    final repo = context.read<CalendarioRepository>();
    final aviso = ScaffoldMessenger.of(context);
    final ocupados = [
      for (final j in widget.jogos)
        if (!j.ehDraft && _mesmoDia(j.inicio, destino) && !a.jogos.contains(j)) j.inicio,
    ];
    final novos = horariosNoDia(destino, ocupados, a.jogos.length);
    final antes = {for (final j in a.jogos) j: j.inicio};
    try {
      await _aplicar(repo, {for (final (i, j) in a.jogos.indexed) j: novos[i]});
      aviso
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              '${a.competicao.sigla}: ${a.jogos.length} '
              '${a.jogos.length == 1 ? 'jogo' : 'jogos'} de ${dataCurta(a.dia)} para ${dataCurta(destino)}.',
            ),
            action: SnackBarAction(label: 'Desfazer', onPressed: () => _aplicar(repo, antes)),
          ),
        );
    } catch (e) {
      aviso.showSnackBar(SnackBar(content: Text('Não foi possível mudar o dia: $e')));
    }
  }

  /// Grava os novos horários: jogos já sorteados mudam no banco da categoria;
  /// datas ainda a definir (e da Copa) viram ajustes do calendário oficial.
  static Future<void> _aplicar(CalendarioRepository repo, Map<JogoDoCalendario, DateTime> destinos) async {
    final ajustes = {...AjustesCalendario.atual};
    var mudouAjuste = false;
    final porTemporada = <String, Map<String, DateTime>>{};
    for (final MapEntry(key: j, value: h) in destinos.entries) {
      final categoria = j.competicao.categoria;
      if (j.partida case final p? when categoria != null) {
        (porTemporada[categoria.temporadaId] ??= {})[p.id] = h;
      } else if (j.oficial case final o?) {
        mudouAjuste = true;
        if (h == o) {
          ajustes.remove(o);
        } else {
          ajustes[o] = h;
        }
      }
    }
    for (final MapEntry(key: t, value: inicios) in porTemporada.entries) {
      await repo.moverPartidas(t, inicios);
    }
    if (mudouAjuste) await repo.salvarAjustes(ajustes);
  }

  static int _parInicial() {
    final hoje = DateTime.now();
    if (hoje.year != _ano) return 1;
    return hoje.month.isOdd ? hoje.month : hoje.month - 1;
  }

  @override
  Widget build(BuildContext context) {
    final porDia = <DateTime, Map<Competicao, List<JogoDoCalendario>>>{};
    for (final j in widget.jogos) {
      if (j.ehDraft || (_filtro != null && j.competicao != _filtro)) continue;
      final d = DateTime(j.inicio.year, j.inicio.month, j.inicio.day);
      (porDia.putIfAbsent(d, () => {})[j.competicao] ??= []).add(j);
    }
    final feriados = {
      for (final f in feriados2027) DateTime(f.data.year, f.data.month, f.data.day): f,
    };
    Widget seta(IconData icone, String rotulo, int? destino) {
      final botao = IconButton.outlined(
        tooltip: rotulo,
        onPressed: destino == null ? null : () => setState(() => _mes = destino),
        icon: Icon(icone),
      );
      if (!widget.editavel || destino == null) return botao;
      // Arrastando uma etiqueta: parar sobre a seta passa o mês.
      return DragTarget<_Arraste>(
        onWillAcceptWithDetails: (_) {
          _virar?.cancel();
          _virar = Timer(const Duration(milliseconds: 600), () {
            if (mounted) setState(() => _mes = destino);
          });
          return false;
        },
        onLeave: (_) => _virar?.cancel(),
        builder: (_, _, _) => botao,
      );
    }

    // Na edição o mês anda de um em um, para levar jogos de um mês ao seguinte.
    final passo = widget.editavel ? 1 : 2;
    return PaginaLarga(
      antes: context.canPop() || widget.editavel
          ? BotaoVoltar(rotulo: 'Voltar', rota: widget.voltarPara)
          : null,
      titulo: widget.editavel ? 'Rearranjar calendário' : 'Calendário completo',
      subtitulo: widget.editavel
          ? 'Arraste uma etiqueta (ex.: M 2) para outro dia, ou toque no dia para mudar '
                'horários. Vale para todas as categorias e a Copa.'
          : 'Todas as categorias e a Copa · temporada $_ano',
      acao: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          if (widget.editavel)
            OutlinedButton.icon(
              onPressed: _voltarAoOficial,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Voltar ao oficial'),
            ),
          OutlinedButton.icon(
            onPressed: () => abrirCalendarioPdf(context, widget.jogos),
            icon: const Icon(Icons.download_rounded),
            label: const Text('Baixar PDF do ano'),
          ),
        ],
      ),
      topo: [
        if (widget.editavel) QuadroInconsistencias(verificarCalendario(widget.jogos)),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            ChipFiltro('Todas', ativo: _filtro == null, onTap: () => _filtrar(null)),
            for (final c in Competicao.values)
              ChipFiltro(c.nome, ativo: _filtro == c, onTap: () => _filtrar(c)),
          ],
        ),
        Wrap(
          spacing: AppSpacing.lg,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            for (final c in Competicao.values)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _Selo(c, c.sigla),
                  const SizedBox(width: AppSpacing.xs),
                  Text(c.nome, style: AppTextStyles.corpo),
                ],
              ),
            DecoratedBox(
              decoration: const BoxDecoration(color: AppColors.cinzaSuave, borderRadius: AppRadius.botao),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Como ler: ', style: AppTextStyles.corpo.copyWith(fontWeight: FontWeight.w700)),
                    const _Selo(Competicao.master, 'M 3'),
                    Text(' = 3 jogos do Master nesse dia', style: AppTextStyles.corpo),
                  ],
                ),
              ),
            ),
          ],
        ),
        LayoutBuilder(
          builder: (context, c) {
            final estreito = c.maxWidth < 640;
            final navegacao = Row(
              mainAxisSize: estreito ? MainAxisSize.max : MainAxisSize.min,
              children: [
                seta(
                  Icons.chevron_left_rounded,
                  widget.editavel ? 'Mês anterior' : 'Meses anteriores',
                  _mes > 1 ? (_mes - passo).clamp(1, 11) : null,
                ),
                _ajustar(
                  estreito,
                  Text(
                    _quatro && _mes < 12
                        ? '${_meses[_mes - 1]} a ${_meses[(_mes + 3).clamp(1, 12) - 1]} de $_ano'
                        : '${_meses[_mes - 1]} e ${_meses[_mes]} de $_ano',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.tituloSecao,
                  ),
                ),
                seta(
                  Icons.chevron_right_rounded,
                  widget.editavel ? 'Próximo mês' : 'Próximos meses',
                  _mes < 11 ? (_mes + passo).clamp(1, 11) : null,
                ),
              ],
            );
            // Estreito (celular): a legenda dos feriados vai para baixo.
            if (estreito) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [navegacao, const SizedBox(height: AppSpacing.sm), const _LegendaFeriado()],
              );
            }
            return Row(children: [navegacao, const Spacer(), const _LegendaFeriado()]);
          },
        ),
      ],
      principal: [
        GradeLarga(
          minimo: 460,
          espaco: AppSpacing.xl,
          children: [
            for (final m in [_mes, _mes + 1, if (_quatro) ...[_mes + 2, _mes + 3]])
              if (m <= 12)
              _GradeMes(
                ano: _ano,
                mes: m,
                porDia: porDia,
                feriados: feriados,
                onMover: widget.editavel ? _mover : null,
                desmembrados: _desmembrados,
                onDia: widget.editavel ? _tocarDia : null,
                escolhendo: _levando != null,
              ),
          ],
        ),
        if (widget.editavel && _mes < 11) _setaVertical(),
      ],
    );
  }
}

class _Selo extends StatelessWidget {
  final Competicao competicao;
  final String texto;
  const _Selo(this.competicao, this.texto);

  @override
  Widget build(BuildContext context) {
    final cor = corDa(competicao);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: cor.withValues(alpha: 0.12),
        borderRadius: const BorderRadius.all(Radius.circular(6)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          texto,
          style: AppTextStyles.rotulo.copyWith(fontSize: 11, color: cor, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

class _LegendaFeriado extends StatelessWidget {
  const _LegendaFeriado();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(
          border: Border.all(color: AppColors.vermelho, width: 1.5),
          borderRadius: const BorderRadius.all(Radius.circular(4)),
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      const Text('Feriado oficial', style: AppTextStyles.corpo),
      const SizedBox(width: AppSpacing.lg),
      Container(
        width: 14,
        height: 14,
        decoration: const BoxDecoration(
          color: AppColors.vermelhoSuave,
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
      const SizedBox(width: AppSpacing.xs),
      const Text('Facultativo ou a confirmar', style: AppTextStyles.corpo),
    ],
  );
}

class _GradeMes extends StatelessWidget {
  final int ano;
  final int mes;
  final Map<DateTime, Map<Competicao, List<JogoDoCalendario>>> porDia;
  final Map<DateTime, Feriado> feriados;

  /// Modo de edição: recebe a etiqueta solta num dia.
  final void Function(_Arraste arraste, DateTime destino)? onMover;

  /// Dias com uma etiqueta por jogo.
  final Set<DateTime> desmembrados;

  /// Toque num dia com mais de um jogo (modo de edição).
  final void Function(DateTime dia, List<JogoDoCalendario> jogos)? onDia;

  /// Há jogos escolhidos para mudar de dia: qualquer dia aceita o toque.
  final bool escolhendo;

  const _GradeMes({
    required this.ano,
    required this.mes,
    required this.porDia,
    required this.feriados,
    this.onMover,
    this.desmembrados = const {},
    this.onDia,
    this.escolhendo = false,
  });

  @override
  Widget build(BuildContext context) {
    final primeiro = DateTime(ano, mes);
    final dias = DateTime(ano, mes + 1, 0).day;
    final vazios = primeiro.weekday - 1; // a semana começa na segunda
    final celulas = <Widget>[
      for (final d in const ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'])
        Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(d, style: AppTextStyles.rotulo.copyWith(color: AppColors.texto2)),
          ),
        ),
      for (var i = 0; i < vazios; i++) const SizedBox.shrink(),
      for (var d = 1; d <= dias; d++) _celula(context, DateTime(ano, mes, d)),
    ];
    final linhas = <TableRow>[];
    for (var i = 0; i < celulas.length; i += 7) {
      final fim = i + 7 > celulas.length ? celulas.length : i + 7;
      linhas.add(
        TableRow(
          children: [
            for (var k = i; k < fim; k++) Padding(padding: const EdgeInsets.all(3), child: celulas[k]),
            for (var k = fim; k < i + 7; k++) const SizedBox.shrink(),
          ],
        ),
      );
    }
    return BlocoLargo(
      titulo: '${_meses[mes - 1]} $ano',
      child: Table(children: linhas),
    );
  }

  Widget _celula(BuildContext context, DateTime dia) {
    final mover = onMover;
    if (mover == null) return _conteudo(context, dia, destacar: false);
    final todos = [for (final l in (porDia[dia] ?? const {}).values) ...l];
    final abrir = onDia;
    return DragTarget<_Arraste>(
      onWillAcceptWithDetails: (d) => !_mesmoDia(d.data.dia, dia),
      onAcceptWithDetails: (d) => mover(d.data, dia),
      builder: (context, candidatos, _) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: abrir == null || (todos.isEmpty && !escolhendo) ? null : () => abrir(dia, todos),
        child: MouseRegion(
          cursor: todos.isEmpty && !escolhendo ? MouseCursor.defer : SystemMouseCursors.click,
          child: _conteudo(context, dia, destacar: candidatos.isNotEmpty),
        ),
      ),
    );
  }

  Widget _conteudo(BuildContext context, DateTime dia, {required bool destacar}) {
    final feriado = feriados[dia];
    final jogos = porDia[dia] ?? const {};
    final todos = [for (final l in jogos.values) ...l];
    final abrir = onDia;
    final VoidCallback? aoTocar = abrir == null ? null : () => abrir(dia, todos);
    final domingo = dia.weekday == DateTime.sunday;
    // Celular: a célula tem uns 40 px; as etiquetas encolhem para caber.
    final estreito = MediaQuery.sizeOf(context).width < 640;
    Widget caber(Widget w) =>
        estreito ? FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: w) : w;
    final rotulo = [
      if (feriado != null) feriado.nome,
      for (final MapEntry(key: c, value: l) in jogos.entries)
        '${l.length} ${l.length == 1 ? 'jogo' : 'jogos'} ${c == Competicao.copaMaster ? 'da' : 'do'} ${c.nome}',
    ];
    return Semantics(
      label: '${dia.day}${rotulo.isEmpty ? '' : ': ${rotulo.join(', ')}'}',
      excludeSemantics: onMover == null,
      child: Container(
        constraints: BoxConstraints(minHeight: estreito ? 56 : 76),
        padding: estreito ? const EdgeInsets.all(3) : const EdgeInsets.fromLTRB(8, 6, 8, 6),
        decoration: BoxDecoration(
          color: feriado != null && !feriado.oficial ? AppColors.vermelhoSuave : AppColors.cartao,
          borderRadius: AppRadius.botao,
          border: Border.all(
            color: destacar
                ? AppColors.verde
                : (feriado != null && feriado.oficial ? AppColors.vermelho : AppColors.linha),
            width: destacar ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${dia.day}',
              style: AppTextStyles.nome.copyWith(
                fontSize: 13,
                color: feriado != null
                    ? AppColors.vermelho
                    : (domingo ? AppColors.dica : AppColors.tinta),
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final MapEntry(key: c, value: l) in jogos.entries)
                  if (onMover == null)
                    caber(_Selo(c, '${c.sigla} ${l.length}'))
                  else if (desmembrados.contains(dia) && l.length > 1)
                    for (final j in l)
                      caber(
                        _SeloArrastavel(
                          _Arraste(c, dia, [j]),
                          texto: '${c.sigla} ${_hora(j.inicio)}',
                          onTap: aoTocar,
                        ),
                      )
                  else
                    caber(_SeloArrastavel(_Arraste(c, dia, l), onTap: aoTocar)),
              ],
            ),
            if (feriado != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  feriado.nome,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.pequeno.copyWith(color: AppColors.vermelho, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

bool _mesmoDia(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Jogos de uma competição num dia, levados juntos ao arrastar a etiqueta.
class _Arraste {
  final Competicao competicao;
  final DateTime dia;
  final List<JogoDoCalendario> jogos;
  const _Arraste(this.competicao, this.dia, this.jogos);
}

/// Etiqueta que se arrasta para outro dia (no celular, segurando).
class _SeloArrastavel extends StatelessWidget {
  final _Arraste arraste;

  /// Texto da etiqueta; sem ele, sigla e número de jogos ("M 2").
  final String? texto;

  /// Toque na etiqueta (abre o dia).
  final VoidCallback? onTap;
  const _SeloArrastavel(this.arraste, {this.texto, this.onTap});

  @override
  Widget build(BuildContext context) {
    final selo = _Selo(
      arraste.competicao,
      texto ?? '${arraste.competicao.sigla} ${arraste.jogos.length}',
    );
    final etapas = {for (final j in arraste.jogos) j.etapa}.join(', ');
    final rotulo = '${arraste.competicao.nome}, ${arraste.jogos.length} '
        '${arraste.jogos.length == 1 ? 'jogo' : 'jogos'} ($etapas). Arraste para outro dia.';
    final arrastando = Material(color: Colors.transparent, child: Transform.scale(scale: 1.15, child: selo));
    final noLugar = Opacity(opacity: 0.35, child: selo);
    final alvo = GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.grab,
        child: Tooltip(message: rotulo, child: selo),
      ),
    );
    return Semantics(
      label: rotulo,
      child: TelaLarga.computador(context)
          ? Draggable<_Arraste>(
              data: arraste,
              feedback: arrastando,
              childWhenDragging: noLugar,
              child: alvo,
            )
          : LongPressDraggable<_Arraste>(
              data: arraste,
              feedback: arrastando,
              childWhenDragging: noLugar,
              child: alvo,
            ),
    );
  }
}

/// "20:30" (hora do jogo nas etiquetas desmembradas).
// ── Janelas do Rearranjar, no desenho aprovado em 14/12/2026 ─────────────────
// Fundo branco, contorno fino, botões com contorno cinza e um botão principal
// escuro. As cores das categorias seguem a legenda do calendário.

const _cinzaBorda = Color(0xFFD5D6D0);
const _escuro = Color(0xFF1C1C1A);
const _destaque = Color(0xFF185FA5);

/// Moldura das janelas do Rearranjar.
class _Janela extends StatelessWidget {
  final String titulo;
  final Widget conteudo;
  final List<Widget> acoes;
  const _Janela({required this.titulo, required this.conteudo, required this.acoes});

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: AppColors.cartao,
    surfaceTintColor: Colors.transparent,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.linha, width: 0.5),
    ),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 22, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo,
              style: AppTextStyles.corpo.copyWith(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.tinta),
            ),
            const SizedBox(height: AppSpacing.md),
            Flexible(child: SingleChildScrollView(child: conteudo)),
            const SizedBox(height: AppSpacing.lg),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (final (i, a) in acoes.indexed) ...[if (i > 0) const SizedBox(width: AppSpacing.sm), a],
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Botão com contorno cinza; [ativo] pinta de azul (o que está sendo editado).
class _BotaoContorno extends StatelessWidget {
  final String rotulo;
  final VoidCallback? onPressed;
  final bool pequeno;
  final bool ativo;
  final IconData? icone;
  const _BotaoContorno(this.rotulo, this.onPressed, {this.pequeno = false, this.ativo = false, this.icone});

  @override
  Widget build(BuildContext context) {
    final cor = ativo ? _destaque : AppColors.tinta;
    final estilo = OutlinedButton.styleFrom(
      foregroundColor: cor,
      backgroundColor: AppColors.cartao,
      side: BorderSide(color: ativo ? _destaque.withValues(alpha: 0.45) : _cinzaBorda),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      minimumSize: Size(0, pequeno ? 34 : 42),
      padding: EdgeInsets.symmetric(horizontal: pequeno ? 12 : 18),
      visualDensity: VisualDensity.compact,
      textStyle: AppTextStyles.corpo.copyWith(fontSize: pequeno ? 14 : 15, fontWeight: FontWeight.w500),
    );
    return icone == null
        ? OutlinedButton(style: estilo, onPressed: onPressed, child: Text(rotulo))
        : OutlinedButton.icon(style: estilo, onPressed: onPressed, icon: Icon(icone, size: 18), label: Text(rotulo));
  }
}

/// Botão principal escuro (uma por janela).
class _BotaoPrincipal extends StatelessWidget {
  final String rotulo;
  final VoidCallback? onPressed;
  const _BotaoPrincipal(this.rotulo, this.onPressed);

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: _escuro,
      foregroundColor: Colors.white,
      disabledBackgroundColor: AppColors.cinzaSuave,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      minimumSize: const Size(0, 42),
      padding: const EdgeInsets.symmetric(horizontal: 18),
      textStyle: AppTextStyles.corpo.copyWith(fontSize: 15, fontWeight: FontWeight.w500),
    ),
    onPressed: onPressed,
    child: Text(rotulo),
  );
}

/// Resultado da janela do dia: novo horário de um jogo.
class _NovoHorario {
  final JogoDoCalendario jogo;
  final DateTime inicio;
  const _NovoHorario(this.jogo, this.inicio);
}

/// Janela do dia: jogos com Horário e Mover; Horário abre a escolha da hora
/// ali mesmo, com os ocupados riscados e "Outro" para qualquer hora.
class _JanelaDia extends StatefulWidget {
  final DateTime dia;
  final List<JogoDoCalendario> jogos;
  final Map<Competicao, List<JogoDoCalendario>> porComp;
  final bool separado;
  final String? conflitos;
  const _JanelaDia({
    required this.dia,
    required this.jogos,
    required this.porComp,
    required this.separado,
    required this.conflitos,
  });

  @override
  State<_JanelaDia> createState() => _JanelaDiaState();
}

class _JanelaDiaState extends State<_JanelaDia> {
  JogoDoCalendario? _editando;
  DateTime? _escolhido;

  List<DateTime> get _ocupados => [
    for (final j in widget.jogos)
      if (j != _editando && !j.ehDraft) j.inicio,
  ];

  void _editar(JogoDoCalendario j) => setState(() {
    _editando = _editando == j ? null : j;
    _escolhido = j.inicio;
  });

  Future<void> _outro() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_escolhido!),
      helpText: 'Horário do jogo',
      builder: (c, filho) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: filho!),
    );
    if (t == null) return;
    final d = widget.dia;
    setState(() => _escolhido = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  static String _descricao(JogoDoCalendario j) =>
      j.mandante != null && j.visitante != null ? '${j.etapa} · ${j.mandante!.sigla} x ${j.visitante!.sigla}' : j.etapa;

  @override
  Widget build(BuildContext context) {
    final editando = _editando;
    final livre = editando == null || horarioLivre(_escolhido!, _ocupados);
    return _Janela(
      titulo: dataCurta(widget.dia),
      conteudo: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.conflitos case final c?)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(color: AppColors.vermelhoSuave, borderRadius: BorderRadius.circular(8)),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, size: 20, color: AppColors.vermelho),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      '$c Só há uma quadra: mude o horário de um deles.',
                      style: AppTextStyles.corpo.copyWith(color: AppColors.vermelho),
                    ),
                  ),
                ],
              ),
            ),
          for (final (i, j) in widget.jogos.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 0.5, color: AppColors.linha),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  _Selo(j.competicao, '${j.competicao.sigla} ${_hora(j.inicio)}'),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(_descricao(j), style: AppTextStyles.corpo.copyWith(color: AppColors.tinta)),
                  ),
                  _BotaoContorno('Horário', () => _editar(j), pequeno: true, ativo: editando == j),
                  const SizedBox(width: AppSpacing.sm),
                  _BotaoContorno(
                    'Mover',
                    () => Navigator.pop(context, _Arraste(j.competicao, widget.dia, [j])),
                    pequeno: true,
                  ),
                ],
              ),
            ),
            if (editando == j) _escolhaDeHorario(j, livre),
          ],
          for (final MapEntry(key: comp, value: l) in widget.porComp.entries)
            if (l.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: _BotaoContorno(
                  'Mover os ${l.length} jogos ${comp.sigla} juntos',
                  () => Navigator.pop(context, _Arraste(comp, widget.dia, l)),
                  pequeno: true,
                  icone: Icons.open_with_rounded,
                ),
              ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Mover: depois toque no dia de destino (no celular é mais fácil que arrastar).'
            '${widget.jogos.length > 1 ? widget.separado ? ' Os jogos deste dia estão separados: cada um tem a própria etiqueta.' : ' Desmembrar mostra uma etiqueta por jogo, para levar só parte deles.' : ''}',
            style: AppTextStyles.pequeno.copyWith(color: AppColors.dica),
          ),
        ],
      ),
      acoes: editando != null
          ? [
              _BotaoContorno('Cancelar', () => setState(() => _editando = null)),
              _BotaoPrincipal(
                'Salvar ${_hora(_escolhido!)}',
                livre ? () => Navigator.pop(context, _NovoHorario(editando, _escolhido!)) : null,
              ),
            ]
          : [
              if (widget.jogos.length > 1)
                _BotaoContorno(widget.separado ? 'Juntar' : 'Desmembrar', () => Navigator.pop(context, true)),
              _BotaoPrincipal('Fechar', () => Navigator.pop(context)),
            ],
    );
  }

  Widget _escolhaDeHorario(JogoDoCalendario j, bool livre) {
    final opcoes = {...horariosDeCostume(widget.dia), j.inicio, _escolhido!}.toList()..sort();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.fundo,
        border: Border.all(color: AppColors.linha),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Novo horário · ${j.competicao.sigla} ${j.etapa}',
            style: AppTextStyles.corpo.copyWith(color: AppColors.texto2, fontSize: 14),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final h in opcoes) _ChipHorario(h, selecionado: h == _escolhido, ocupado: !horarioLivre(h, _ocupados), aoTocar: () => setState(() => _escolhido = h)),
              _ChipHorario(null, selecionado: false, ocupado: false, aoTocar: _outro),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            livre
                ? 'Riscado: já ocupado por outro jogo do dia.'
                : 'Às ${_hora(_escolhido!)} já tem jogo (ou fica a menos de 1 hora de outro). Só há uma quadra.',
            style: AppTextStyles.pequeno.copyWith(color: livre ? AppColors.texto2 : AppColors.vermelho),
          ),
        ],
      ),
    );
  }
}

/// Horário para escolher; sem [horario], é o "Outro" (relógio).
class _ChipHorario extends StatelessWidget {
  final DateTime? horario;
  final bool selecionado;
  final bool ocupado;
  final VoidCallback aoTocar;
  const _ChipHorario(this.horario, {required this.selecionado, required this.ocupado, required this.aoTocar});

  @override
  Widget build(BuildContext context) {
    final h = horario;
    final cor = selecionado ? _destaque : (ocupado ? AppColors.dica : AppColors.tinta);
    final estilo = AppTextStyles.corpo.copyWith(
      fontSize: 15,
      color: cor,
      decoration: ocupado ? TextDecoration.lineThrough : null,
    );
    return Material(
      color: AppColors.cartao,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: selecionado ? _destaque : _cinzaBorda, width: selecionado ? 2 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: aoTocar,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: selecionado ? 13 : 14, vertical: selecionado ? 7 : 8),
          child: h == null
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.schedule_rounded, size: 18, color: AppColors.tinta),
                    const SizedBox(width: 6),
                    Text('Outro', style: estilo),
                  ],
                )
              : Text(_hora(h), style: estilo),
        ),
      ),
    );
  }
}


String _hora(DateTime h) => '${h.hour.toString().padLeft(2, '0')}:${h.minute.toString().padLeft(2, '0')}';
