import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/theme/app_colors.dart';
import '../../calendario/consistencia_calendario.dart';
import '../../../shared/links.dart';
import '../../../shared/widgets/livro_de_regras.dart';
import '../../../shared/theme/app_spacing.dart';
import '../../../shared/theme/app_text_styles.dart';
import '../../../shared/widgets/basicos.dart';
import '../organizacao_controller.dart';
import '../organizacao_shell.dart';
import '../../../shared/layout/tela_larga.dart';

/// O6 · Organização · Gestão
class GestaoScreen extends StatelessWidget {
  /// Rota aberta ao lado (computador), para marcar a seção.
  final String? rotaAtual;
  const GestaoScreen({super.key, this.rotaAtual});

  bool _aberta(String rota) {
    final atual = rotaAtual;
    if (atual == null) return false;
    // Na raiz, o computador mostra os times.
    if (atual == '/organizacao/gestao') return rota.endsWith('/times');
    return atual.startsWith(rota);
  }

  @override
  Widget build(BuildContext context) => ComOrg(
    builder: (context, o) {
      Widget grupo(String titulo, List<Widget> itens) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TituloSecao(titulo),
          Cartao(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Column(children: itens),
          ),
        ],
      );

      Widget item(String texto, {required String rota}) => ListTile(
        selected: _aberta(rota),
        selectedTileColor: AppColors.verdeSuave,
        selectedColor: AppColors.verde,
        title: Text(texto, style: AppTextStyles.rotulo),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
        onTap: () => context.go(rota),
      );

      return ListView(
        padding: TelaLarga.margens(context),
        children: [
          CabecalhoTela('Gestão', subtitulo: o.dados.nome),
          const SizedBox(height: AppSpacing.md),
          Text(
            o.categorias.length == 1
                ? 'Esta conta organiza a categoria ${o.categoria.nome} e só altera os dados dela.'
                : 'Esta conta organiza: ${o.categorias.map((c) => c.nome).join(', ')}.',
            style: AppTextStyles.pequeno,
          ),
          const SizedBox(height: AppSpacing.md),
          if (o.superconta) ...[
            grupo('Calendário', [
              ListTile(
                leading: const Icon(Icons.edit_calendar_rounded, color: AppColors.verde),
                title: const Text('Rearranjar calendário', style: AppTextStyles.rotulo),
                subtitle: const Text(
                  'Arraste os jogos de todas as categorias para outros dias',
                  style: AppTextStyles.pequeno,
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
                onTap: () => context.push('/calendario/rearranjar'),
              ),
            ]),
            const SizedBox(height: AppSpacing.sm),
            const ConsistenciaCalendario(),
          ],
          grupo('Times e elencos', [
            item('Times e elencos', rota: '/organizacao/gestao/times'),
            item('Importar elencos', rota: '/organizacao/gestao/elencos'),
            item(
              o.movimentacoes.isEmpty ? 'Movimentações' : 'Movimentações (${o.movimentacoes.length})',
              rota: '/organizacao/gestao/movimentacoes',
            ),
          ]),
          grupo('Regulamento', [
            if (urlLivroDeRegras(o.categoria) case final url?)
              ListTile(
                title: const Text('Livro de regras 2027', style: AppTextStyles.rotulo),
                subtitle: const Text('Abre o documento do regulamento (Google Docs)', style: AppTextStyles.pequeno),
                trailing: const Icon(Icons.open_in_new_rounded, color: AppColors.dica, size: 20),
                onTap: () => abrirLink(url),
              ),
            item('Parâmetros', rota: '/organizacao/gestao/parametros'),
            item(
              o.dados.decisoes.isEmpty || o.dados.demonstracao
                  ? 'Decisões e punições'
                  : 'Decisões e punições (${o.dados.decisoes.length})',
              rota: '/organizacao/gestao/decisoes',
            ),
          ]),
          grupo('Acessos', [
            item(
              o.pedidos.isEmpty ? 'Pedidos de vínculo' : 'Pedidos de vínculo (${o.pedidos.length})',
              rota: '/organizacao/gestao/pedidos',
            ),
            item(
              o.aprovados.isEmpty ? 'Contas vinculadas' : 'Contas vinculadas (${o.aprovados.length})',
              rota: '/organizacao/gestao/contas',
            ),
            if (o.superconta)
              ListTile(
                selected: _aberta('/organizacao/gestao/permissoes'),
                selectedTileColor: AppColors.verdeSuave,
                selectedColor: AppColors.verde,
                title: const Text('Permissões', style: AppTextStyles.rotulo),
                subtitle: const Text(
                  'Organizadores, supercontas e dirigentes',
                  style: AppTextStyles.pequeno,
                ),
                trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
                onTap: () => context.go('/organizacao/gestao/permissoes'),
              ),
          ]),
          grupo('Trev.ia', [
            ListTile(
              selected: _aberta('/organizacao/gestao/ia'),
              selectedTileColor: AppColors.verdeSuave,
              selectedColor: AppColors.verde,
              leading: const Icon(Icons.sports, color: AppColors.verde),
              title: const Text('Configurações da IA', style: AppTextStyles.rotulo),
              subtitle: const Text('Instruções e documentos que a Trev.ia lê', style: AppTextStyles.pequeno),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
              onTap: () => context.go('/organizacao/gestao/ia'),
            ),
          ]),
          grupo('Histórico', [
            item('Campeões', rota: '/organizacao/gestao/campeoes'),
          ]),
          grupo('Conta', [
            ListTile(
              title: Text('Entrou como ${o.sessao.email}', style: AppTextStyles.pequeno),
            ),
            ListTile(
              title: const Text('Trocar de perfil', style: AppTextStyles.rotulo),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.dica),
              onTap: () => context.push('/entrar'),
            ),
            ListTile(
              title: const Text('Sair da conta', style: AppTextStyles.rotulo),
              trailing: const Icon(Icons.logout_rounded, color: AppColors.dica),
              onTap: () async {
                await context.read<OrganizacaoController>().sair();
                if (context.mounted) context.go('/entrar');
              },
            ),
          ]),
        ],
      );
    },
  );
}
