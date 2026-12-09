import 'package:calcio_regras/calcio_regras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/repositories/auth_repository.dart';
import '../../../shared/links.dart';
import '../../../domain/entities/categoria.dart';
import '../../../domain/entities/temporada.dart';
import '../../../domain/entities/usuario.dart';
import '../../../shared/widgets/livro_de_regras.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../avisos.dart';
import '../participante_controller.dart';
import 'participante_inicio_screen.dart';
import '../../../shared/layout/tela_larga.dart';

/// P3 · Participante · Perfil
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  Future<void> _excluir(BuildContext context) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Excluir conta?'),
        content: const Text(
          'Seu login e o pedido de vínculo serão apagados. Súmulas e cartões do '
          'campeonato continuam registrados, como manda o regulamento.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Excluir', style: TextStyle(color: AppColors.vermelho)),
          ),
        ],
      ),
    );
    if (confirmar != true || !context.mounted) return;
    try {
      await context.read<ParticipanteController>().excluirConta();
      if (context.mounted) context.go('/entrar');
    } on FalhaLogin catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.mensagem)));
      }
    }
  }

  Future<void> _editarDados(BuildContext context, Pessoa eu) async {
    final controller = context.read<ParticipanteController>();
    final avisos = ScaffoldMessenger.of(context);
    final r = await showDialog<(String, int?, Posicao?)>(
      context: context,
      builder: (_) => MeusDadosDialog(eu: eu, colegas: controller.colegas()),
    );
    if (r == null) return;
    try {
      await controller.editarMeusDados(nome: r.$1, numero: r.$2, posicao: r.$3);
      avisos.showSnackBar(const SnackBar(content: Text('Seus dados foram atualizados.')));
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')));
    }
  }

  @override
  Widget build(BuildContext context) => ComParticipante(
    builder: (context, p) {
      final s = p.pessoal;
      final avisos = avisosDoParticipante(p).length;
      final iniciais = s.pessoa.nome
          .split(' ')
          .where((x) => x.isNotEmpty)
          .take(2)
          .map((x) => x[0])
          .join();

      Widget item(String texto, IconData icone, VoidCallback onTap, {Color? cor}) => ListTile(
        leading: Icon(icone, color: cor ?? AppColors.texto2),
        title: Text(texto, style: AppTextStyles.rotulo.copyWith(color: cor)),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
        onTap: onTap,
      );

      return ListView(
        padding: TelaLarga.margens(context),
        children: [
          const CabecalhoTela('Perfil'),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: AppColors.verdeSuave,
                child: Text(
                  iniciais,
                  style: AppTextStyles.tituloSecao.copyWith(color: AppColors.verde),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.pessoa.nome, style: AppTextStyles.tituloSecao),
                    Text('${p.papel.rotulo} · ${s.time.nome}', style: AppTextStyles.subtitulo),
                    Text(p.usuario.email, style: AppTextStyles.pequeno),
                  ],
                ),
              ),
            ],
          ),
          if (s.pessoa.funcao == Funcao.atleta) ...[
            const TituloSecao('Meus dados'),
            Cartao(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: ListTile(
                key: const ValueKey('meus-dados'),
                leading: const Icon(Icons.badge_outlined, color: AppColors.texto2),
                title: Text(
                  [
                    if (s.pessoa.numero != null) 'Nº ${s.pessoa.numero}',
                    s.pessoa.posicao?.rotulo ?? 'Posição não informada',
                  ].join(' · '),
                  style: AppTextStyles.rotulo,
                ),
                subtitle: const Text('Mudar nome, número ou posição', style: AppTextStyles.pequeno),
                trailing: const Icon(Icons.edit_outlined, color: AppColors.dica, size: 20),
                onTap: () => _editarDados(context, s.pessoa),
              ),
            ),
          ],
          const TituloSecao('Avisos'),
          Cartao(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: item(
              avisos == 0 ? 'Pendências e suspensões' : 'Pendências e suspensões ($avisos)',
              Icons.notifications_none_rounded,
              () => context.go('/participante/avisos'),
            ),
          ),
          const TituloSecao('Regulamento'),
          for (final c in {
            for (final v in p.usuario.vinculos)
              if (v.status == StatusVinculo.aprovado) ?Categoria.deTemporada(v.temporadaId),
          }) ...[
            CartaoLivroDeRegras(c),
            const SizedBox(height: AppSpacing.sm),
          ],
          const TituloSecao('Conta'),
          Cartao(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(
              children: [
                item('Trocar de perfil', Icons.swap_horiz_rounded, () => context.push('/entrar')),
                item(
                  'Política de privacidade',
                  Icons.privacy_tip_outlined,
                  () => abrirLink(urlPrivacidade),
                ),
                item('Suporte', Icons.help_outline_rounded, () => abrirLink(urlSuporte)),
                item('Sair', Icons.logout_rounded, () async {
                  await context.read<ParticipanteController>().sair();
                  if (context.mounted) context.go('/entrar');
                }),
                item(
                  'Excluir conta',
                  Icons.delete_outline_rounded,
                  () => _excluir(context),
                  cor: AppColors.vermelho,
                ),
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Nome, número e posição de quem está logado. Devolve (nome, número,
/// posição), ou nulo.
class MeusDadosDialog extends StatefulWidget {
  final Pessoa eu;

  /// Os outros do elenco, para não repetir número.
  final List<Pessoa> colegas;
  const MeusDadosDialog({super.key, required this.eu, required this.colegas});

  @override
  State<MeusDadosDialog> createState() => _MeusDadosDialogState();
}

class _MeusDadosDialogState extends State<MeusDadosDialog> {
  late final _nome = TextEditingController(text: widget.eu.nome);
  late final _numero = TextEditingController(text: widget.eu.numero?.toString() ?? '');
  late Posicao? _posicao = widget.eu.posicaoDeLinha;

  @override
  void dispose() {
    _nome.dispose();
    _numero.dispose();
    super.dispose();
  }

  int? get _numeroDigitado => int.tryParse(_numero.text.trim());

  String? get _erroNumero {
    if (_numero.text.trim().isEmpty) return null;
    final n = _numeroDigitado;
    if (n == null || n < 1 || n > 99) return 'De 1 a 99.';
    final dono = widget.colegas.where((x) => x.numero == n).firstOrNull;
    if (dono != null) return 'Já é de ${dono.nome}.';
    return null;
  }

  bool get _valido {
    final nome = _nome.text.trim();
    return nome.isNotEmpty && nome.length <= 60 && _erroNumero == null;
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Meus dados'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('meu-nome'),
            controller: _nome,
            onChanged: (_) => setState(() {}),
            textCapitalization: TextCapitalization.words,
            maxLength: 60,
            decoration: const InputDecoration(
              labelText: 'Nome',
              helperText: 'Como aparece na súmula e no elenco.',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('meu-numero'),
            controller: _numero,
            onChanged: (_) => setState(() {}),
            keyboardType: TextInputType.number,
            maxLength: 2,
            decoration: InputDecoration(labelText: 'Número da camisa', errorText: _erroNumero),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text('Posição', style: AppTextStyles.rotulo),
          const SizedBox(height: AppSpacing.sm),
          if (widget.eu.goleiro)
            const Text(
              'Goleiro. Para mudar, fale com a Organização.',
              style: AppTextStyles.pequeno,
            )
          else
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final x in Posicao.values.where((x) => x != Posicao.goleiro))
                  ChoiceChip(
                    label: Text(x.rotulo),
                    selected: _posicao == x,
                    onSelected: (sim) => setState(() => _posicao = sim ? x : null),
                  ),
              ],
            ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(
        onPressed: _valido
            ? () => Navigator.pop(context, (_nome.text.trim(), _numeroDigitado, _posicao))
            : null,
        child: const Text('Salvar'),
      ),
    ],
  );
}
