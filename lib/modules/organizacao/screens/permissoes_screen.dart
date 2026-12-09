import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/entities/categoria.dart';
import '../../../domain/entities/superconta.dart';
import '../../../domain/repositories/organizacao_repository.dart';
import '../../../shared/layout/tela_larga.dart';
import '../../../shared/theme/app_colors.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../../../shared/widgets/escudo.dart';
import '../organizacao_controller.dart';
import '../organizacao_shell.dart';
import 'pedidos_screen.dart';

/// Gestão › Permissões (só supercontas): quem organiza cada categoria, quem
/// é superconta e quem é o dirigente de cada time.
class PermissoesScreen extends StatelessWidget {
  const PermissoesScreen({super.key});

  @override
  Widget build(BuildContext context) => ComOrg(
    builder: (context, o) {
      if (!o.superconta) {
        return ListView(
          padding: TelaLarga.margens(context),
          children: const [
            VoltarGestao(),
            ListaVazia(
              icone: Icons.lock_outline_rounded,
              titulo: 'Acesso restrito',
              texto: 'Só as supercontas definem as permissões.',
            ),
          ],
        );
      }
      final repo = context.read<OrganizacaoRepository>();
      return StreamBuilder<List<ContaOrganizacao>>(
        stream: repo.observarContas(),
        builder: (context, s) {
          final contas = s.data;
          return ListView(
            padding: TelaLarga.margens(context),
            children: [
              const VoltarGestao(),
              const CabecalhoTela('Permissões', subtitulo: 'Organização, supercontas e dirigentes'),
              const TituloSecao('Organização e supercontas'),
              const Text(
                'Organizadores alteram os dados das categorias marcadas. Supercontas também '
                'rearranjam o calendário e definem estas permissões.',
                style: AppTextStyles.pequeno,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (s.hasError)
                Text('Não foi possível carregar as contas.', style: AppTextStyles.corpo.copyWith(color: AppColors.vermelho))
              else if (contas == null)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.lg),
                  child: Center(child: CircularProgressIndicator(color: AppColors.verde)),
                )
              else
                for (final c in contas)
                  ListTile(
                    key: ValueKey('conta-org-${c.uid}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.email, style: AppTextStyles.rotulo),
                    subtitle: Text(
                      [
                        if (ehSuperconta(c.email)) 'Superconta fixa' else if (c.superconta) 'Superconta',
                        c.categorias.isEmpty
                            ? 'Sem categoria'
                            : c.categorias.map((x) => x.nome).join(', '),
                      ].join(' · '),
                      style: AppTextStyles.pequeno,
                    ),
                    trailing: const Icon(Icons.edit_outlined, color: AppColors.dica, size: 20),
                    onTap: () => _editar(context, o, conta: c),
                  ),
              const SizedBox(height: AppSpacing.sm),
              OutlinedButton.icon(
                onPressed: () => _editar(context, o),
                icon: const Icon(Icons.person_add_alt_1_outlined),
                label: const Text('Adicionar conta'),
              ),
              TituloSecao('Dirigentes · ${o.categoria.nome}'),
              const Text(
                'Toque no time para marcar o dirigente (no jogador, "Dirigente do time"). '
                'Para outra categoria, troque no seletor do topo.',
                style: AppTextStyles.pequeno,
              ),
              const SizedBox(height: AppSpacing.sm),
              for (final t in [...o.dados.times]..sort((a, b) => a.nome.compareTo(b.nome)))
                Builder(
                  builder: (context) {
                    final dirigente = o.dados.pessoas
                        .where((p) => p.timeId == t.id && p.ativo && p.dirigente)
                        .firstOrNull;
                    final emails = dirigente == null
                        ? const <String>[]
                        : [for (final u in o.contasDe(dirigente.id)) u.email];
                    return ListTile(
                      key: ValueKey('dirigente-${t.id}'),
                      contentPadding: EdgeInsets.zero,
                      leading: Escudo(t, tamanho: 32),
                      title: Text(t.nome, style: AppTextStyles.rotulo),
                      subtitle: Text(
                        dirigente == null
                            ? 'Sem dirigente'
                            : [dirigente.nome, if (emails.isEmpty) 'sem conta ligada' else ...emails]
                                  .join(' · '),
                        style: AppTextStyles.pequeno.copyWith(
                          color: dirigente == null ? AppColors.vermelho : null,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
                      onTap: () => context.go('/organizacao/gestao/times/${t.id}'),
                    );
                  },
                ),
            ],
          );
        },
      );
    },
  );

  Future<void> _editar(BuildContext context, OrgPronta o, {ContaOrganizacao? conta}) async {
    final repo = context.read<OrganizacaoRepository>();
    final avisos = ScaffoldMessenger.of(context);
    final r = await showDialog<_Resultado>(
      context: context,
      builder: (_) => _ContaDialog(conta: conta, propria: conta?.uid == o.sessao.uid),
    );
    if (r == null) return;
    try {
      if (r.remover) {
        await repo.removerConta(conta!.uid);
        avisos.showSnackBar(SnackBar(content: Text('${conta.email} saiu da Organização.')));
        return;
      }
      final uid = conta?.uid ?? await repo.uidPorEmail(r.email);
      if (uid == null) {
        avisos.showSnackBar(
          SnackBar(
            content: Text(
              '${r.email} ainda não entrou no app. Peça para entrar uma vez (como Participante) '
              'e tente de novo.',
            ),
          ),
        );
        return;
      }
      await repo.salvarConta(
        ContaOrganizacao(
          uid: uid,
          email: conta?.email ?? r.email,
          categorias: r.categorias,
          superconta: r.superconta,
        ),
      );
      avisos.showSnackBar(SnackBar(content: Text('Acesso de ${conta?.email ?? r.email} salvo.')));
    } catch (_) {
      avisos.showSnackBar(const SnackBar(content: Text('Não foi possível salvar. Tente de novo.')));
    }
  }
}

class _Resultado {
  final String email;
  final List<Categoria> categorias;
  final bool superconta;
  final bool remover;
  const _Resultado(this.email, this.categorias, this.superconta, {this.remover = false});
}

/// Adiciona (sem [conta]) ou edita o acesso de uma conta.
class _ContaDialog extends StatefulWidget {
  final ContaOrganizacao? conta;

  /// É a conta de quem está mexendo: não pode se tirar nem perder a superconta.
  final bool propria;
  const _ContaDialog({this.conta, this.propria = false});

  @override
  State<_ContaDialog> createState() => _ContaDialogState();
}

class _ContaDialogState extends State<_ContaDialog> {
  final _email = TextEditingController();
  late final Set<Categoria> _categorias = {...?widget.conta?.categorias};
  late bool _superconta = widget.conta?.superconta ?? false;

  bool get _fixa => ehSuperconta(widget.conta?.email);

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  bool get _emailValido => widget.conta != null || RegExp(r'^\S+@\S+\.\S+$').hasMatch(_email.text.trim());

  @override
  Widget build(BuildContext context) {
    final c = widget.conta;
    return AlertDialog(
      title: Text(c == null ? 'Adicionar conta' : c.email),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (c == null) ...[
              TextField(
                key: const ValueKey('campo-email'),
                controller: _email,
                onChanged: (_) => setState(() {}),
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mail da conta',
                  helperText: 'A pessoa precisa ter entrado no app uma vez.',
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            const Text('Organiza', style: AppTextStyles.rotulo),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final x in Categoria.values)
                  FilterChip(
                    label: Text(x.nome),
                    selected: _categorias.contains(x),
                    onSelected: (sim) =>
                        setState(() => sim ? _categorias.add(x) : _categorias.remove(x)),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            SwitchListTile(
              key: const ValueKey('campo-superconta'),
              contentPadding: EdgeInsets.zero,
              title: const Text('Superconta', style: AppTextStyles.rotulo),
              subtitle: Text(
                _fixa
                    ? 'Superconta fixa: não dá para tirar por aqui.'
                    : widget.propria
                    ? 'Você não pode tirar a sua própria superconta.'
                    : 'Rearranja o calendário e define estas permissões.',
                style: AppTextStyles.pequeno,
              ),
              value: _fixa || _superconta,
              onChanged: _fixa || (widget.propria && _superconta)
                  ? null
                  : (v) => setState(() => _superconta = v),
            ),
          ],
        ),
      ),
      actions: [
        if (c != null && !widget.propria && !_fixa)
          TextButton(
            onPressed: () => Navigator.pop(context, _Resultado(c.email, const [], false, remover: true)),
            child: const Text('Tirar da Organização', style: TextStyle(color: AppColors.vermelho)),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          onPressed: _emailValido && _categorias.isNotEmpty
              ? () => Navigator.pop(
                  context,
                  _Resultado(
                    c?.email ?? _email.text.trim().toLowerCase(),
                    [for (final x in Categoria.values) if (_categorias.contains(x)) x],
                    _superconta,
                  ),
                )
              : null,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
