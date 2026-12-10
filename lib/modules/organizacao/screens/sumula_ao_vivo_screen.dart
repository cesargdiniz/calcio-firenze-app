import 'dart:async';
import 'dart:math';

import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/entities/sumula_ao_vivo.dart';
import '../../../domain/entities/temporada.dart';
import '../../../domain/repositories/sumula_ao_vivo_repository.dart';
import '../../../domain/usecases/montar_sumula_ao_vivo.dart';
import '../../../shared/layout/folha.dart';
import '../../../shared/layout/tela_larga.dart';
import '../../../shared/links.dart';
import '../../../shared/pdf/saida_pdf.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../organizacao_controller.dart';
import '../organizacao_shell.dart';
import 'pedidos_screen.dart';

const _verdeEscuro = Color(0xFF0E3B24);

/// Endereço do link que o árbitro abre para assinar.
String linkDaAssinatura(String codigo) => '$siteOficial/#/s/$codigo';

/// Código aleatório do link (sem letras que se confundem).
String novoCodigoAssinatura([Random? sorteio]) {
  const letras = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  final r = sorteio ?? Random.secure();
  return List.generate(10, (_) => letras[r.nextInt(letras.length)]).join();
}

/// Mensagem do WhatsApp, já com o link, para a mesa só tocar em enviar.
Uri linkWhatsApp(ArbitroSumula a, String titulo, String codigo) {
  var numero = a.telefone.replaceAll(RegExp(r'\D'), '');
  if (numero.length <= 11) numero = '55$numero';
  final primeiro = a.nome.trim().split(RegExp(r'\s+')).first;
  final texto =
      'Calcio Firenze: $primeiro, a súmula de $titulo está pronta. '
      'Confira e assine: ${linkDaAssinatura(codigo)}';
  return Uri.parse('https://wa.me/$numero?text=${Uri.encodeComponent(texto)}');
}

/// Súmula ao vivo: a mesa marca a presença, registra gols, cartões e
/// chegadas durante o jogo, envia ao árbitro para assinar e publica.
class SumulaAoVivoScreen extends StatelessWidget {
  final String partidaId;
  const SumulaAoVivoScreen({super.key, required this.partidaId});

  @override
  Widget build(BuildContext context) => ComOrg(
    builder: (context, o) {
      final p = o.dados.partidas.where((x) => x.id == partidaId).firstOrNull;
      if (p == null) return const Center(child: Text('Jogo não encontrado.'));
      final repo = context.read<SumulaAoVivoRepository>();
      return StreamBuilder<SumulaAoVivo?>(
        key: ValueKey('${o.dados.id}/${p.id}'),
        stream: repo.observar(o.dados.id, p.id),
        builder: (context, snap) {
          if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.verde));
          }
          return _Mesa(
            dados: o.dados,
            partida: p,
            sumula: snap.data ?? SumulaAoVivo.nova(p),
          );
        },
      );
    },
  );
}

class _Mesa extends StatelessWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;

  const _Mesa({required this.dados, required this.partida, required this.sumula});

  @override
  Widget build(BuildContext context) => switch (sumula.etapa) {
    EtapaAoVivo.presenca => _Presenca(dados: dados, partida: partida, sumula: sumula),
    EtapaAoVivo.fim => _Fim(dados: dados, partida: partida, sumula: sumula),
    _ => _Jogo(dados: dados, partida: partida, sumula: sumula),
  };
}

/// Grava a súmula ao vivo; um erro aparece na tela, sem perder o que já foi
/// registrado (o Firestore guarda no aparelho e envia quando puder).
Future<void> _gravar(BuildContext context, DadosTemporada dados, SumulaAoVivo nova) async {
  final avisos = ScaffoldMessenger.of(context);
  try {
    await context.read<SumulaAoVivoRepository>().salvar(dados.id, nova);
  } catch (_) {
    avisos.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')));
  }
}

Time _timeDe(DadosTemporada d, String id) => d.times.firstWhere((t) => t.id == id);

/// Cabeçalho escuro com os dois times e o placar.
class _Placar extends StatelessWidget {
  final DadosTemporada dados;
  final SumulaAoVivo sumula;
  final String selo;
  final Widget? meio;

  const _Placar({required this.dados, required this.sumula, required this.selo, this.meio});

  @override
  Widget build(BuildContext context) {
    Widget time(String id) {
      final t = _timeDe(dados, id);
      return Expanded(
        child: Column(
          children: [
            Escudo(t, tamanho: 40),
            const SizedBox(height: AppSpacing.xs),
            Text(
              t.nome,
              textAlign: TextAlign.center,
              style: AppTextStyles.nome.copyWith(color: Colors.white, fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(color: _verdeEscuro, borderRadius: AppRadius.cartao),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: sumula.etapa.emJogo ? AppColors.vermelho : Colors.white,
                borderRadius: AppRadius.chip,
              ),
              child: Text(
                selo,
                style: AppTextStyles.rotulo.copyWith(
                  fontSize: 11,
                  color: sumula.etapa.emJogo ? Colors.white : _verdeEscuro,
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              time(sumula.mandanteId),
              Column(
                children: [
                  Text(
                    '${sumula.golsMandante} : ${sumula.golsVisitante}',
                    style: AppTextStyles.placar.copyWith(color: Colors.white, fontSize: 40),
                  ),
                  ?meio,
                ],
              ),
              time(sumula.visitanteId),
            ],
          ),
        ],
      ),
    );
  }
}

// ───────────────────────────── 1 · Presença ─────────────────────────────

class _Presenca extends StatefulWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  const _Presenca({required this.dados, required this.partida, required this.sumula});

  @override
  State<_Presenca> createState() => _PresencaState();
}

class _PresencaState extends State<_Presenca> {
  late String _time = widget.partida.mandanteId;
  late final Set<String> _fora = foraDoJogo(widget.dados, widget.partida);

  SumulaAoVivo get s => widget.sumula;

  void _alternar(String pessoaId) {
    final presentes = {...s.presentes};
    if (!presentes.remove(pessoaId)) presentes.add(pessoaId);
    _gravar(context, widget.dados, s.copiar(presentes: presentes));
  }

  Future<void> _comecar() async {
    final poucos = [
      for (final t in [s.mandanteId, s.visitanteId])
        if (s.presentes.where((id) => widget.dados.pessoas.any((x) => x.id == id && x.timeId == t)).length < 4)
          _time2(t).nome,
    ];
    if (poucos.isNotEmpty) {
      final seguir = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Menos de 4 atletas'),
          content: Text(
            '${poucos.join(' e ')} ${poucos.length > 1 ? 'têm' : 'tem'} menos de 4 atletas '
            'presentes (art. 4). Começar mesmo assim?',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Voltar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Começar')),
          ],
        ),
      );
      if (seguir != true || !mounted) return;
    }
    await _gravar(
      context,
      widget.dados,
      s.copiar(etapa: EtapaAoVivo.primeiroTempo, inicio1: DateTime.now()),
    );
  }

  Time _time2(String id) => _timeDe(widget.dados, id);

  @override
  Widget build(BuildContext context) {
    final atletas = atletasDoJogo(widget.dados, widget.partida, _time);
    int presentesDe(String t) => atletasDoJogo(
      widget.dados,
      widget.partida,
      t,
    ).where((x) => s.presentes.contains(x.id)).length;
    final largo = TelaLarga.computador(context);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: TelaLarga.margens(context),
            children: [
              VoltarGestao(rotulo: 'Jogo', rota: '/organizacao/jogos/${widget.partida.id}'),
              CabecalhoTela(
                'Presença',
                subtitulo: '${_time2(s.mandanteId).nome} x ${_time2(s.visitanteId).nome}',
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'Marque quem está presente. Quem chegar depois entra pelo botão '
                '"Chegou atleta", durante o jogo.',
                style: AppTextStyles.corpo,
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  for (final t in [s.mandanteId, s.visitanteId])
                    ChipFiltro(
                      '${_time2(t).nome} · ${presentesDe(t)}/${atletasDoJogo(widget.dados, widget.partida, t).length}',
                      ativo: t == _time,
                      onTap: () => setState(() => _time = t),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              if (atletas.isEmpty)
                const Text(
                  'Elenco ainda não importado. Importe em Gestão → Importar elencos.',
                  style: AppTextStyles.pequeno,
                ),
              GridView.count(
                crossAxisCount: largo ? 3 : 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: largo ? 3.6 : 2.9,
                children: [
                  for (final x in atletas)
                    _CaixaPresenca(
                      pessoa: x,
                      marcado: s.presentes.contains(x.id),
                      bloqueado: _fora.contains(x.id),
                      onTap: () => _alternar(x.id),
                    ),
                ],
              ),
            ],
          ),
        ),
        _Rodape(
          children: [
            FilledButton(onPressed: _comecar, child: const Text('Começar 1º tempo')),
          ],
        ),
      ],
    );
  }
}

class _CaixaPresenca extends StatelessWidget {
  final Pessoa pessoa;
  final bool marcado;
  final bool bloqueado;
  final VoidCallback onTap;

  const _CaixaPresenca({
    required this.pessoa,
    required this.marcado,
    required this.bloqueado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Semantics(
    checked: marcado,
    enabled: !bloqueado,
    child: Material(
      color: bloqueado
          ? AppColors.vermelhoSuave
          : marcado
          ? AppColors.verdeSuave
          : AppColors.cartao,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.botao,
        side: BorderSide(color: marcado ? AppColors.verde : AppColors.linha),
      ),
      child: InkWell(
        borderRadius: AppRadius.botao,
        onTap: bloqueado ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            children: [
              Icon(
                bloqueado
                    ? Icons.block_rounded
                    : marcado
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                color: bloqueado
                    ? AppColors.vermelho
                    : marcado
                    ? AppColors.verde
                    : AppColors.dica,
                size: 22,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${pessoa.numero ?? '–'} ${pessoa.nome}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.nome.copyWith(fontSize: 13),
                    ),
                    if (bloqueado)
                      Text(
                        'Suspenso ou impedido',
                        style: AppTextStyles.pequeno.copyWith(color: AppColors.vermelho),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Rodape extends StatelessWidget {
  final List<Widget> children;
  const _Rodape({required this.children});

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: AppColors.fundo,
      border: Border(top: BorderSide(color: AppColors.linha)),
    ),
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, w) in children.indexed) ...[
              if (i > 0) const SizedBox(height: AppSpacing.sm),
              w,
            ],
          ],
        ),
      ),
    ),
  );
}

// ─────────────────────────── 2 · Jogo em andamento ───────────────────────────

/// Relógio do tempo em andamento. Nos testes, fica parado.
class Cronometro extends StatefulWidget {
  final DateTime? inicio;
  final TextStyle estilo;

  /// Desligado nos testes de tela (o relógio não deixa a tela "assentar").
  static bool animar = true;

  const Cronometro({super.key, required this.inicio, required this.estilo});

  @override
  State<Cronometro> createState() => _CronometroState();
}

class _CronometroState extends State<Cronometro> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (Cronometro.animar) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inicio = widget.inicio;
    if (inicio == null) return Text('--:--', style: widget.estilo);
    final d = DateTime.now().difference(inicio);
    final seg = d.isNegative ? 0 : d.inSeconds;
    final mm = (seg ~/ 60).toString().padLeft(2, '0');
    final ss = (seg % 60).toString().padLeft(2, '0');
    return Text('$mm:$ss', style: widget.estilo);
  }
}

class _Jogo extends StatelessWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  const _Jogo({required this.dados, required this.partida, required this.sumula});

  SumulaAoVivo get s => sumula;

  Future<void> _registrar(BuildContext context, String timeId, TipoLance tipo) async {
    final escolha = await abrirFolha<_Escolha>(
      context,
      (_) => _FolhaLance(dados: dados, partida: partida, sumula: s, timeId: timeId, tipo: tipo),
    );
    if (escolha == null || !context.mounted) return;
    if (escolha.chegou) return _chegada(context);
    final (tempo, minuto) = s.momento(DateTime.now());
    await _gravar(
      context,
      dados,
      s.copiar(
        lances: [
          ...s.lances,
          LanceAoVivo(
            tipo: escolha.tipo,
            pessoaId: escolha.pessoaId!,
            timeId: escolha.timeDaPessoa,
            tempo: tempo,
            minuto: minuto,
          ),
        ],
      ),
    );
  }

  Future<void> _chegada(BuildContext context) async {
    final quem = await abrirFolha<Pessoa>(
      context,
      (_) => _FolhaChegada(dados: dados, partida: partida, sumula: s),
    );
    if (quem == null || !context.mounted) return;
    final (tempo, minuto) = s.momento(DateTime.now());
    await _gravar(
      context,
      dados,
      s.copiar(
        lances: [
          ...s.lances,
          LanceAoVivo(
            tipo: TipoLance.chegada,
            pessoaId: quem.id,
            timeId: quem.timeId,
            tempo: tempo,
            minuto: minuto,
          ),
        ],
      ),
    );
  }

  Future<void> _desfazer(BuildContext context, int indice) async {
    final l = s.lances[indice];
    final textos = TextosSumulaAoVivo(dados, partida, s);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Desfazer lance?'),
        content: Text('${_rotuloLance(l.tipo)} · ${textos.numeroENome(l.pessoaId)} · ${l.momento}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Manter')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desfazer')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    await _gravar(context, dados, s.copiar(lances: [...s.lances]..removeAt(indice)));
  }

  Future<void> _avancar(BuildContext context) async {
    final agora = DateTime.now();
    switch (s.etapa) {
      case EtapaAoVivo.primeiroTempo:
        await _gravar(context, dados, s.copiar(etapa: EtapaAoVivo.intervalo, fim1: agora));
      case EtapaAoVivo.intervalo:
        await _gravar(context, dados, s.copiar(etapa: EtapaAoVivo.segundoTempo, inicio2: agora));
      case EtapaAoVivo.segundoTempo:
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Encerrar o jogo?'),
            content: const Text('Depois você confere a súmula e envia ao árbitro para assinar.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Voltar')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Fim de jogo')),
            ],
          ),
        );
        if (ok == true && context.mounted) {
          await _gravar(context, dados, s.copiar(etapa: EtapaAoVivo.fim, fim2: agora));
        }
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = TextosSumulaAoVivo(dados, partida, s);
    int presentesDe(String t) =>
        atletasDoJogo(dados, partida, t).where((x) => s.presente(x.id)).length;
    final selo = switch (s.etapa) {
      EtapaAoVivo.primeiroTempo => 'AO VIVO · 1º tempo',
      EtapaAoVivo.segundoTempo => 'AO VIVO · 2º tempo',
      _ => 'Intervalo',
    };

    Widget botoes(String timeId) {
      final t = _timeDe(dados, timeId);
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(t.nome, textAlign: TextAlign.center, style: AppTextStyles.rotulo),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: 64,
              child: FilledButton.icon(
                onPressed: () => _registrar(context, timeId, TipoLance.gol),
                icon: const Icon(Icons.sports_soccer_rounded),
                label: const Text('Gol'),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Expanded(
                  child: _BotaoCartao(
                    cor: AppColors.amarelo,
                    rotulo: 'Amarelo',
                    onTap: () => _registrar(context, timeId, TipoLance.amarelo),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: _BotaoCartao(
                    cor: AppColors.vermelho,
                    rotulo: 'Vermelho',
                    onTap: () => _registrar(context, timeId, TipoLance.vermelho),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: TelaLarga.margens(context),
            children: [
              VoltarGestao(rotulo: 'Jogo', rota: '/organizacao/jogos/${partida.id}'),
              _Placar(
                dados: dados,
                sumula: s,
                selo: selo,
                meio: s.etapa.emJogo
                    ? Cronometro(
                        inicio: s.inicioDoTempo,
                        estilo: AppTextStyles.nome.copyWith(color: const Color(0xFFBFE3CD)),
                      )
                    : null,
              ),
              const SizedBox(height: AppSpacing.lg),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  botoes(s.mandanteId),
                  const SizedBox(width: AppSpacing.md),
                  botoes(s.visitanteId),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              OutlinedButton.icon(
                onPressed: () => _chegada(context),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Chegou atleta'),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Presentes: ${textos.sigla(s.mandanteId)} ${presentesDe(s.mandanteId)} · '
                '${textos.sigla(s.visitanteId)} ${presentesDe(s.visitanteId)}',
                textAlign: TextAlign.center,
                style: AppTextStyles.pequeno,
              ),
              const TituloSecao('Lances'),
              if (s.lances.isEmpty)
                const Text('Nenhum lance ainda.', style: AppTextStyles.corpo),
              for (final (i, l) in s.lances.indexed.toList().reversed)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Cartao(
                  padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                  child: Row(
                    children: [
                      SizedBox(width: 56, child: Text(l.momento, style: AppTextStyles.rotulo)),
                      _IconeLance(l.tipo),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          '${_rotuloLance(l.tipo)} · ${textos.numeroENome(l.pessoaId)} '
                          '(${textos.sigla(l.timeId)})',
                          style: AppTextStyles.corpo.copyWith(color: AppColors.tinta),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Desfazer',
                        onPressed: () => _desfazer(context, i),
                        icon: const Icon(Icons.undo_rounded, color: AppColors.dica),
                      ),
                    ],
                  ),
                ),
                ),
            ],
          ),
        ),
        _Rodape(
          children: [
            FilledButton(
              onPressed: () => _avancar(context),
              child: Text(switch (s.etapa) {
                EtapaAoVivo.primeiroTempo => 'Fim do 1º tempo',
                EtapaAoVivo.intervalo => 'Começar 2º tempo',
                _ => 'Fim de jogo',
              }),
            ),
          ],
        ),
      ],
    );
  }
}

String _rotuloLance(TipoLance t) => switch (t) {
  TipoLance.gol => 'Gol',
  TipoLance.golContra => 'Gol contra',
  TipoLance.amarelo => 'Amarelo',
  TipoLance.vermelho => 'Vermelho',
  TipoLance.chegada => 'Chegou',
};

class _IconeLance extends StatelessWidget {
  final TipoLance tipo;
  const _IconeLance(this.tipo);

  @override
  Widget build(BuildContext context) => switch (tipo) {
    TipoLance.gol || TipoLance.golContra => const Icon(
      Icons.sports_soccer_rounded,
      size: 18,
      color: AppColors.verde,
    ),
    TipoLance.chegada => const Icon(Icons.login_rounded, size: 18, color: AppColors.texto2),
    _ => Container(
      width: 11,
      height: 15,
      decoration: BoxDecoration(
        color: tipo == TipoLance.amarelo ? AppColors.amarelo : AppColors.vermelho,
        borderRadius: BorderRadius.circular(2),
      ),
    ),
  };
}

class _BotaoCartao extends StatelessWidget {
  final Color cor;
  final String rotulo;
  final VoidCallback onTap;
  const _BotaoCartao({required this.cor, required this.rotulo, required this.onTap});

  @override
  Widget build(BuildContext context) => OutlinedButton(
    onPressed: onTap,
    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 14,
          decoration: BoxDecoration(color: cor, borderRadius: BorderRadius.circular(2)),
        ),
        const SizedBox(width: 6),
        Flexible(child: Text(rotulo, overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}

/// Resposta da folha de lance.
class _Escolha {
  final TipoLance tipo;
  final String? pessoaId;
  final String timeDaPessoa;

  /// A mesa tocou em "Não está na lista? Marcar que chegou".
  final bool chegou;

  const _Escolha(this.tipo, this.pessoaId, this.timeDaPessoa) : chegou = false;
  const _Escolha.chegou() : tipo = TipoLance.chegada, pessoaId = null, timeDaPessoa = '', chegou = true;
}

/// 3 · Registrar um lance: escolha pelo número dos presentes.
class _FolhaLance extends StatefulWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  final String timeId;
  final TipoLance tipo;

  const _FolhaLance({
    required this.dados,
    required this.partida,
    required this.sumula,
    required this.timeId,
    required this.tipo,
  });

  @override
  State<_FolhaLance> createState() => _FolhaLanceState();
}

class _FolhaLanceState extends State<_FolhaLance> {
  late TipoLance _tipo = widget.tipo;

  bool get _ehGol => widget.tipo == TipoLance.gol;

  @override
  Widget build(BuildContext context) {
    final s = widget.sumula;
    final nomeTime = _timeDe(widget.dados, widget.timeId).nome;
    final adversario = _timeDe(widget.dados, s.adversario(widget.timeId));
    // Gol contra: quem fez é do time adversário.
    final timeDaPessoa = _tipo == TipoLance.golContra ? adversario.id : widget.timeId;
    final (tempo, minuto) = s.momento(DateTime.now());
    final quando = minuto == 0 ? 'intervalo' : "$minuto' do $tempoº tempo";
    final atletas = atletasDoJogo(widget.dados, widget.partida, timeDaPessoa)
        .where((x) => s.presente(x.id) && !s.expulso(x.id))
        .toList();
    final titulo = switch (widget.tipo) {
      TipoLance.amarelo => 'Amarelo · $nomeTime · $quando',
      TipoLance.vermelho => 'Vermelho · $nomeTime · $quando',
      _ => 'Gol da $nomeTime · $quando',
    };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, FolhaLateral.ativa(context) ? 24 : 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(titulo, style: AppTextStyles.tituloSecao.copyWith(fontSize: 18)),
            if (_ehGol) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  ChipFiltro(
                    'Gol',
                    ativo: _tipo == TipoLance.gol,
                    onTap: () => setState(() => _tipo = TipoLance.gol),
                  ),
                  ChipFiltro(
                    'Gol contra (${adversario.nome})',
                    ativo: _tipo == TipoLance.golContra,
                    onTap: () => setState(() => _tipo = TipoLance.golContra),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Text(
              _tipo == TipoLance.golContra ? 'Quem fez contra' : 'Toque no número',
              style: AppTextStyles.rotulo,
            ),
            const SizedBox(height: AppSpacing.sm),
            if (atletas.isEmpty)
              const Text('Nenhum atleta presente neste time.', style: AppTextStyles.corpo),
            Flexible(
              child: GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.sm,
                childAspectRatio: 1.05,
                children: [
                  for (final x in atletas)
                    Material(
                      color: AppColors.cartao,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.botao,
                        side: BorderSide(color: AppColors.linha),
                      ),
                      child: InkWell(
                        borderRadius: AppRadius.botao,
                        onTap: () => Navigator.pop(context, _Escolha(_tipo, x.id, timeDaPessoa)),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                x.numero == null ? '–' : '${x.numero}',
                                style: AppTextStyles.placar.copyWith(fontSize: 22),
                              ),
                              Text(
                                x.nome.split(' ').first,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.pequeno.copyWith(color: AppColors.texto2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.pop(context, const _Escolha.chegou()),
              child: const Text('Não está na lista? Marcar que chegou'),
            ),
            OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          ],
        ),
      ),
    );
  }
}

/// 3b · Chegou atleta: quem não estava presente no início.
class _FolhaChegada extends StatefulWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  const _FolhaChegada({required this.dados, required this.partida, required this.sumula});

  @override
  State<_FolhaChegada> createState() => _FolhaChegadaState();
}

class _FolhaChegadaState extends State<_FolhaChegada> {
  late String _time = widget.sumula.mandanteId;
  late final Set<String> _fora = foraDoJogo(widget.dados, widget.partida);

  @override
  Widget build(BuildContext context) {
    final s = widget.sumula;
    final ausentes = atletasDoJogo(widget.dados, widget.partida, _time)
        .where((x) => !s.presente(x.id))
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, FolhaLateral.ativa(context) ? 24 : 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Chegou atleta', style: AppTextStyles.tituloSecao.copyWith(fontSize: 18)),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'A súmula guarda o minuto e o tempo da chegada.',
              style: AppTextStyles.corpo,
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final t in [s.mandanteId, s.visitanteId])
                  ChipFiltro(
                    _time2(t),
                    ativo: t == _time,
                    onTap: () => setState(() => _time = t),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (ausentes.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('Todos deste time já estão presentes.', style: AppTextStyles.corpo),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final x in ausentes)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 36,
                            child: Text(
                              x.numero == null ? '–' : '${x.numero}',
                              style: AppTextStyles.placar.copyWith(fontSize: 18),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  x.nome,
                                  style: _fora.contains(x.id)
                                      ? AppTextStyles.nome.copyWith(
                                          decoration: TextDecoration.lineThrough,
                                          color: AppColors.dica,
                                        )
                                      : AppTextStyles.nome,
                                ),
                                if (_fora.contains(x.id))
                                  Text(
                                    'Suspenso ou impedido',
                                    style: AppTextStyles.pequeno.copyWith(color: AppColors.vermelho),
                                  ),
                              ],
                            ),
                          ),
                          if (!_fora.contains(x.id))
                            FilledButton(
                              onPressed: () => Navigator.pop(context, x),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(96, 40),
                                maximumSize: const Size(140, 48),
                              ),
                              child: const Text('Chegou'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _time2(String id) => _timeDe(widget.dados, id).nome;
}

// ───────────────────────────── 4 · Fim de jogo ─────────────────────────────

class _Fim extends StatefulWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  const _Fim({required this.dados, required this.partida, required this.sumula});

  @override
  State<_Fim> createState() => _FimState();
}

class _FimState extends State<_Fim> {
  late final _nome = TextEditingController(text: widget.sumula.arbitro?.nome ?? '');
  late final _telefone = TextEditingController(text: widget.sumula.arbitro?.telefone ?? '');
  bool _ocupado = false;

  SumulaAoVivo get s => widget.sumula;
  DadosTemporada get d => widget.dados;
  Partida get p => widget.partida;

  @override
  void dispose() {
    _nome.dispose();
    _telefone.dispose();
    super.dispose();
  }

  String get _digitos => _telefone.text.replaceAll(RegExp(r'\D'), '');
  bool get _arbitroOk => _nome.text.trim().length >= 3 && _digitos.length >= 10 && _digitos.length <= 13;

  Future<void> _escolherMelhor() async {
    final m = await abrirFolha<MelhorDaPartida>(
      context,
      (_) => _FolhaMelhor(dados: d, partida: p, sumula: s),
    );
    if (m != null && mounted) await _gravar(context, d, s.copiar(melhor: m));
  }

  Future<void> _enviar() async {
    final repo = context.read<SumulaAoVivoRepository>();
    final avisos = ScaffoldMessenger.of(context);
    final arbitro = ArbitroSumula(nome: _nome.text.trim(), telefone: _digitos);
    final textos = TextosSumulaAoVivo(d, p, s);
    final codigo = novoCodigoAssinatura();
    final agora = DateTime.now();
    setState(() => _ocupado = true);
    try {
      await repo.criarPedido(
        PedidoAssinatura(
          codigo: codigo,
          temporadaId: d.id,
          partidaId: p.id,
          arbitroNome: arbitro.nome,
          telefoneMascarado: arbitro.telefoneMascarado,
          titulo: textos.titulo,
          descricao: textos.descricao,
          gols: textos.gols,
          cartoes: [...textos.cartoes, ...textos.chegadas],
          criadoEm: agora,
          expiraEm: agora.add(const Duration(hours: 48)),
        ),
      );
      await repo.salvar(d.id, s.copiar(arbitro: arbitro, codigo: codigo));
    } catch (_) {
      avisos.showSnackBar(
        const SnackBar(content: Text('Não foi possível enviar. Confira a internet e tente de novo.')),
      );
      return;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
    await _abrirWhatsApp(arbitro, textos.titulo, codigo, avisos);
  }

  Future<void> _abrirWhatsApp(
    ArbitroSumula a,
    String titulo,
    String codigo,
    ScaffoldMessengerState avisos,
  ) async {
    try {
      await abrirLink(linkWhatsApp(a, titulo, codigo).toString());
    } catch (_) {
      avisos.showSnackBar(
        const SnackBar(
          content: Text('Não foi possível abrir o WhatsApp. Use "Reenviar pelo WhatsApp".'),
        ),
      );
    }
  }

  Future<void> _reenviar() async {
    final a = s.arbitro;
    final c = s.codigo;
    if (a == null || c == null) return;
    await _abrirWhatsApp(a, TextosSumulaAoVivo(d, p, s).titulo, c, ScaffoldMessenger.of(context));
  }

  /// Desfaz o envio para corrigir a súmula; o link antigo deixa de valer.
  Future<void> _corrigir() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Corrigir a súmula?'),
        content: const Text(
          'O link enviado ao árbitro deixa de valer. Depois de corrigir, envie de novo.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Voltar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Corrigir')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final antigo = s.codigo;
    if (antigo != null) {
      try {
        await context.read<SumulaAoVivoRepository>().excluirPedido(antigo);
      } catch (_) {
        // Sem internet: o pedido antigo continua, mas não é mais o desta súmula.
      }
    }
    if (!mounted) return;
    await _gravar(
      context,
      d,
      SumulaAoVivo(
        partidaId: s.partidaId,
        mandanteId: s.mandanteId,
        visitanteId: s.visitanteId,
        etapa: EtapaAoVivo.segundoTempo,
        presentes: s.presentes,
        lances: s.lances,
        inicio1: s.inicio1,
        fim1: s.fim1,
        inicio2: s.inicio2,
        melhor: s.melhor,
        arbitro: s.arbitro,
      ),
    );
  }

  Future<void> _publicar(PedidoAssinatura pedido) async {
    final org = context.read<OrganizacaoController>();
    final repo = context.read<SumulaAoVivoRepository>();
    final avisos = ScaffoldMessenger.of(context);
    final publicada = s.copiar(
      observacoes: pedido.observacoes ?? '',
      assinatura: AssinaturaSumula(
        nome: pedido.arbitroNome,
        telefoneMascarado: pedido.telefoneMascarado,
        assinadaEm: pedido.assinadaEm!,
        codigo: pedido.codigo,
      ),
      publicada: true,
    );
    setState(() => _ocupado = true);
    try {
      await org.salvarPartida(p.comSumula(publicada.paraSumula()));
      await repo.salvar(d.id, publicada);
      if (!mounted) return;
      avisos.showSnackBar(
        const SnackBar(content: Text('Súmula publicada. Tabela e disciplina atualizadas.')),
      );
      context.go('/organizacao/jogos/${p.id}');
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('Não foi possível publicar. Tente de novo.')));
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textos = TextosSumulaAoVivo(d, p, s);
    final codigo = s.codigo;
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: TelaLarga.margens(context),
            children: [
              VoltarGestao(rotulo: 'Jogo', rota: '/organizacao/jogos/${p.id}'),
              _Placar(dados: d, sumula: s, selo: s.publicada ? 'Publicada' : 'Fim de jogo'),
              const SizedBox(height: AppSpacing.md),
              _Resumo(textos: textos),
              if (textos.suspensos.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(top: AppSpacing.md),
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: const BoxDecoration(
                    color: AppColors.amareloSuave,
                    borderRadius: AppRadius.botao,
                  ),
                  child: Text(
                    '${textos.suspensos.join(' e ')} '
                    '${textos.suspensos.length > 1 ? 'ficam suspensos' : 'fica suspenso'} no próximo '
                    'jogo. As multas entram nas pendências ao publicar.',
                    style: AppTextStyles.corpo.copyWith(color: AppColors.tinta),
                  ),
                ),
              const TituloSecao('Melhor da partida'),
              Cartao(
                onTap: codigo == null ? _escolherMelhor : null,
                child: Row(
                  children: [
                    const Icon(Icons.star_rounded, color: AppColors.amarelo),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        s.melhor == null
                            ? 'Escolher (opcional)'
                            : '${textos.numeroENome(s.melhor!.pessoaId)} · ${textos.sigla(s.melhor!.timeId)}',
                        style: AppTextStyles.nome,
                      ),
                    ),
                    if (codigo == null) const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
                  ],
                ),
              ),
              if (codigo == null) ...[
                const TituloSecao('Árbitro'),
                TextField(
                  controller: _nome,
                  onChanged: (_) => setState(() {}),
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nome do árbitro',
                    border: OutlineInputBorder(borderRadius: AppRadius.botao),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _telefone,
                  onChanged: (_) => setState(() {}),
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9 ()+-]'))],
                  decoration: const InputDecoration(
                    labelText: 'WhatsApp do árbitro (com DDD)',
                    hintText: '(81) 98765-4321',
                    border: OutlineInputBorder(borderRadius: AppRadius.botao),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'O botão abre o WhatsApp deste celular já com a mensagem e o link. '
                  'O árbitro confere, escreve as observações e assina.',
                  style: AppTextStyles.pequeno,
                ),
              ] else
                _Assinatura(
                  codigo: codigo,
                  arbitro: s.arbitro,
                  publicada: s.publicada,
                  ocupado: _ocupado,
                  onReenviar: _reenviar,
                  onCorrigir: _corrigir,
                  onPublicar: _publicar,
                ),
            ],
          ),
        ),
        _Rodape(
          children: [
            if (codigo == null)
              FilledButton.icon(
                onPressed: _ocupado || !_arbitroOk ? null : _enviar,
                icon: const Icon(Icons.send_rounded),
                label: const Text('Enviar ao árbitro para assinar'),
              ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => abrirSumulaAoVivoPdf(context, d, p, s),
                    child: const Text('Súmula em PDF'),
                  ),
                ),
                if (codigo == null) ...[
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _gravar(
                        context,
                        d,
                        SumulaAoVivo(
                          partidaId: s.partidaId,
                          mandanteId: s.mandanteId,
                          visitanteId: s.visitanteId,
                          etapa: EtapaAoVivo.segundoTempo,
                          presentes: s.presentes,
                          lances: s.lances,
                          inicio1: s.inicio1,
                          fim1: s.fim1,
                          inicio2: s.inicio2,
                          melhor: s.melhor,
                          arbitro: s.arbitro,
                        ),
                      ),
                      child: const Text('Voltar ao 2º tempo'),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Resumo extends StatelessWidget {
  final TextosSumulaAoVivo textos;
  const _Resumo({required this.textos});

  @override
  Widget build(BuildContext context) {
    final gols = textos.gols;
    final cartoes = textos.cartoes;
    final chegadas = textos.chegadas;
    return Cartao(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Gols (${gols.length})', style: AppTextStyles.nome),
          if (gols.isEmpty) const Text('Nenhum.', style: AppTextStyles.corpo),
          for (final g in gols) Text(g, style: AppTextStyles.corpo),
          const SizedBox(height: AppSpacing.md),
          Text('Cartões (${cartoes.length})', style: AppTextStyles.nome),
          if (cartoes.isEmpty) const Text('Nenhum.', style: AppTextStyles.corpo),
          for (final c in cartoes) Text(c, style: AppTextStyles.corpo),
          if (chegadas.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            const Text('Chegadas', style: AppTextStyles.nome),
            for (final c in chegadas) Text(c, style: AppTextStyles.corpo),
          ],
        ],
      ),
    );
  }
}

/// Situação do pedido de assinatura enviado ao árbitro.
class _Assinatura extends StatelessWidget {
  final String codigo;
  final ArbitroSumula? arbitro;
  final bool publicada;
  final bool ocupado;
  final VoidCallback onReenviar;
  final VoidCallback onCorrigir;
  final ValueChanged<PedidoAssinatura> onPublicar;

  const _Assinatura({
    required this.codigo,
    required this.arbitro,
    required this.publicada,
    required this.ocupado,
    required this.onReenviar,
    required this.onCorrigir,
    required this.onPublicar,
  });

  @override
  Widget build(BuildContext context) => StreamBuilder<PedidoAssinatura?>(
    stream: context.read<SumulaAoVivoRepository>().observarPedido(codigo),
    builder: (context, snap) {
      final pedido = snap.data;
      final children = <Widget>[const TituloSecao('Assinatura do árbitro')];
      if (pedido == null) {
        children.add(const Text('Carregando o pedido…', style: AppTextStyles.corpo));
      } else if (!pedido.assinado) {
        final expirado = pedido.expirado(DateTime.now());
        children.addAll([
          Cartao(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  expirado
                      ? 'O link expirou sem assinatura.'
                      : 'Aguardando a assinatura de ${pedido.arbitroNome}.',
                  style: AppTextStyles.nome,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Enviado para o WhatsApp ${pedido.telefoneMascarado}. '
                  'Esta tela muda sozinha quando ele assinar.',
                  style: AppTextStyles.corpo,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: expirado ? null : onReenviar,
                  child: const Text('Reenviar pelo WhatsApp'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: OutlinedButton(onPressed: onCorrigir, child: const Text('Corrigir súmula')),
              ),
            ],
          ),
        ]);
      } else {
        final em = pedido.assinadaEm!;
        children.addAll([
          Cartao(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.verified_rounded, color: AppColors.verde),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Assinada por ${pedido.arbitroNome} em '
                        '${TextosSumulaAoVivo.dataDe(em)} às ${TextosSumulaAoVivo.horaDe(em)}',
                        style: AppTextStyles.nome,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  (pedido.observacoes ?? '').trim().isEmpty
                      ? 'Sem observações.'
                      : 'Observações: ${pedido.observacoes!.trim()}',
                  style: AppTextStyles.corpo,
                ),
                Text('Código de validação: ${pedido.codigo}', style: AppTextStyles.pequeno),
              ],
            ),
          ),
          if (!publicada) ...[
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: ocupado ? null : () => onPublicar(pedido),
              icon: const Icon(Icons.check_circle_outline_rounded),
              label: const Text('Publicar resultado'),
            ),
            const SizedBox(height: AppSpacing.xs),
            const Text(
              'Ao publicar, o resultado entra na tabela e os cartões geram pendências e '
              'suspensões.',
              style: AppTextStyles.pequeno,
            ),
          ],
        ]);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    },
  );
}

/// Melhor da partida entre os atletas presentes dos dois times.
class _FolhaMelhor extends StatefulWidget {
  final DadosTemporada dados;
  final Partida partida;
  final SumulaAoVivo sumula;
  const _FolhaMelhor({required this.dados, required this.partida, required this.sumula});

  @override
  State<_FolhaMelhor> createState() => _FolhaMelhorState();
}

class _FolhaMelhorState extends State<_FolhaMelhor> {
  late String _time = widget.sumula.melhor?.timeId ?? widget.sumula.mandanteId;

  @override
  Widget build(BuildContext context) {
    final s = widget.sumula;
    final atletas = atletasDoJogo(widget.dados, widget.partida, _time)
        .where((x) => s.presente(x.id))
        .toList();
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, FolhaLateral.ativa(context) ? 24 : 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Melhor da partida', style: AppTextStyles.tituloSecao.copyWith(fontSize: 18)),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final t in [s.mandanteId, s.visitanteId])
                  ChipFiltro(
                    _timeDe(widget.dados, t).nome,
                    ativo: t == _time,
                    onTap: () => setState(() => _time = t),
                  ),
              ],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final x in atletas)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      selected: s.melhor?.pessoaId == x.id,
                      selectedColor: AppColors.verde,
                      leading: SizedBox(
                        width: 32,
                        child: Text(x.numero == null ? '–' : '${x.numero}', style: AppTextStyles.rotulo),
                      ),
                      title: Text(x.nome, style: AppTextStyles.nome),
                      onTap: () =>
                          Navigator.pop(context, MelhorDaPartida(pessoaId: x.id, timeId: _time)),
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
