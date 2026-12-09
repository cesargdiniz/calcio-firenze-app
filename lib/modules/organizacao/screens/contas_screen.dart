import 'package:calcio_regras/calcio_regras.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/entities/temporada.dart';
import '../../../domain/entities/usuario.dart';
import '../../../shared/layout/tela_larga.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../organizacao_controller.dart';
import '../organizacao_shell.dart';
import 'pedidos_screen.dart';

/// Gestão · Contas vinculadas: o e-mail de cada conta aprovada e a pessoa do
/// elenco a que ela está ligada. A Organização liga a conta a outro jogador
/// ou desfaz o vínculo.
class ContasScreen extends StatelessWidget {
  const ContasScreen({super.key});

  @override
  Widget build(BuildContext context) => ComOrg(
    builder: (context, o) {
      final times = [...o.dados.times]..sort((a, b) => a.nome.compareTo(b.nome));
      String nomeDe(Usuario u) => o.pessoa(o.vinculo(u)!.pessoaId)?.nome ?? u.nome;
      List<Usuario> doTime(String timeId) =>
          o.aprovados.where((u) => o.vinculo(u)?.timeId == timeId).toList()
            ..sort((a, b) => nomeDe(a).compareTo(nomeDe(b)));
      final semTime = o.aprovados
          .where((u) => o.vinculo(u) != null && o.time(o.vinculo(u)!.timeId) == null)
          .toList();
      return ListView(
        padding: TelaLarga.margens(context),
        children: [
          const VoltarGestao(),
          CabecalhoTela(
            'Contas vinculadas',
            subtitulo: o.aprovados.isEmpty
                ? 'Nenhuma conta aprovada'
                : '${o.aprovados.length} ${o.aprovados.length == 1 ? 'conta aprovada' : 'contas aprovadas'}',
          ),
          const Text(
            'Toque numa conta para ligá-la a outro jogador ou desfazer o vínculo.',
            style: AppTextStyles.pequeno,
          ),
          const SizedBox(height: AppSpacing.md),
          if (o.aprovados.isEmpty)
            const ListaVazia(
              titulo: 'Nenhuma conta',
              texto: 'Quando a Organização aprovar um pedido de vínculo, a conta aparece aqui.',
            ),
          for (final t in times)
            if (doTime(t.id) case final contas when contas.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
                child: Row(
                  children: [
                    Escudo(t, tamanho: 24),
                    const SizedBox(width: AppSpacing.sm),
                    Text('${t.nome} · ${contas.length}', style: AppTextStyles.rotulo),
                  ],
                ),
              ),
              for (final u in contas) _Conta(u, o),
            ],
          for (final u in semTime) _Conta(u, o),
        ],
      );
    },
  );
}

class _Conta extends StatelessWidget {
  final Usuario usuario;
  final OrgPronta o;
  const _Conta(this.usuario, this.o);

  @override
  Widget build(BuildContext context) {
    final v = o.vinculo(usuario)!;
    final pessoa = o.pessoa(v.pessoaId);
    return ListTile(
      key: ValueKey('conta-${usuario.uid}'),
      contentPadding: EdgeInsets.zero,
      title: Text(usuario.email, style: AppTextStyles.rotulo),
      subtitle: Text(
        [
          pessoa?.nome ?? 'Fora do elenco',
          v.papel.rotulo,
          if (pessoa?.numero != null) '#${pessoa!.numero}',
          if (pessoa != null && !pessoa.ativo) 'saiu do elenco',
        ].join(' · '),
        style: AppTextStyles.pequeno.copyWith(
          color: pessoa == null || !pessoa.ativo ? AppColors.vermelho : null,
        ),
      ),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
      onTap: () => _opcoes(context),
    );
  }

  Future<void> _opcoes(BuildContext context) async {
    final controller = context.read<OrganizacaoController>();
    final avisos = ScaffoldMessenger.of(context);
    final escolha = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(title: Text(usuario.email, style: AppTextStyles.rotulo)),
            ListTile(
              leading: const Icon(Icons.swap_horiz_rounded),
              title: const Text('Ligar a outro jogador'),
              onTap: () => Navigator.pop(c, 'trocar'),
            ),
            ListTile(
              leading: const Icon(Icons.link_off_rounded, color: AppColors.vermelho),
              title: const Text('Desfazer o vínculo'),
              onTap: () => Navigator.pop(c, 'remover'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || escolha == null) return;
    try {
      if (escolha == 'remover') {
        final sim = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Desfazer o vínculo?'),
            content: Text(
              '${usuario.email} deixa de ver a área do participante nesta categoria. '
              'A conta pode pedir vínculo de novo.',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
              FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desfazer')),
            ],
          ),
        );
        if (sim != true) return;
        await controller.removerVinculo(usuario.uid);
        avisos.showSnackBar(SnackBar(content: Text('Vínculo de ${usuario.email} desfeito.')));
      } else {
        final novo = await showDialog<(Pessoa, Papel)>(
          context: context,
          builder: (_) => TrocarVinculoDialog(usuario: usuario, org: o),
        );
        if (novo == null) return;
        await controller.mudarVinculo(usuario.uid, novo.$1, novo.$2);
        avisos.showSnackBar(
          SnackBar(content: Text('${usuario.email} agora está ligada a ${novo.$1.nome}.')),
        );
      }
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')));
    }
  }
}

/// Escolhe o time, a pessoa e o papel. Devolve a escolha, ou nulo.
class TrocarVinculoDialog extends StatefulWidget {
  final Usuario usuario;
  final OrgPronta org;
  const TrocarVinculoDialog({super.key, required this.usuario, required this.org});

  @override
  State<TrocarVinculoDialog> createState() => _TrocarVinculoDialogState();
}

class _TrocarVinculoDialogState extends State<TrocarVinculoDialog> {
  late final Vinculo _atual = widget.org.vinculo(widget.usuario)!;
  late String? _timeId = widget.org.time(_atual.timeId)?.id;
  late String? _pessoaId = _atual.pessoaId;
  late Papel _papel = _atual.papel;

  List<Pessoa> get _elenco {
    final l = widget.org.dados.pessoas.where((p) => p.timeId == _timeId && p.ativo).toList()
      ..sort((a, b) => a.nome.compareTo(b.nome));
    return l;
  }

  /// Outra conta já ligada à pessoa escolhida.
  Usuario? get _ocupada {
    final id = _pessoaId;
    if (id == null) return null;
    return widget.org.contasDe(id).where((u) => u.uid != widget.usuario.uid).firstOrNull;
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.org;
    final times = [...o.dados.times]..sort((a, b) => a.nome.compareTo(b.nome));
    final pessoa = _pessoaId == null ? null : o.pessoa(_pessoaId!);
    final ocupada = _ocupada;
    final igual =
        _pessoaId == _atual.pessoaId && _papel == _atual.papel && _timeId == _atual.timeId;
    return AlertDialog(
      title: const Text('Ligar a outro jogador'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.usuario.email, style: AppTextStyles.pequeno),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              key: const ValueKey('escolher-time'),
              initialValue: _timeId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Time'),
              items: [
                for (final t in times) DropdownMenuItem(value: t.id, child: Text(t.nome)),
              ],
              onChanged: (id) => setState(() {
                _timeId = id;
                _pessoaId = null;
              }),
            ),
            const SizedBox(height: AppSpacing.md),
            DropdownButtonFormField<String>(
              key: ValueKey('escolher-pessoa-$_timeId'),
              initialValue: _elenco.any((p) => p.id == _pessoaId) ? _pessoaId : null,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Jogador'),
              items: [
                for (final p in _elenco)
                  DropdownMenuItem(
                    value: p.id,
                    child: Text(p.numero == null ? p.nome : '${p.numero} · ${p.nome}'),
                  ),
              ],
              onChanged: (id) => setState(() => _pessoaId = id),
            ),
            const SizedBox(height: AppSpacing.md),
            const Text('Função', style: AppTextStyles.rotulo),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final p in Papel.values)
                  ChoiceChip(
                    label: Text(p.rotulo),
                    selected: _papel == p,
                    onSelected: (_) => setState(() => _papel = p),
                  ),
              ],
            ),
            if (ocupada != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                '${pessoa?.nome ?? 'Esse jogador'} já está ligado a ${ocupada.email}. '
                'Desfaça aquele vínculo antes.',
                style: AppTextStyles.corpo.copyWith(color: AppColors.vermelho),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: pessoa == null || ocupada != null || igual
              ? null
              : () => Navigator.pop(context, (pessoa, _papel)),
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
