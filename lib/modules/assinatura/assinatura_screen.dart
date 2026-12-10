import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/sumula_ao_vivo_repository.dart';
import '../../domain/usecases/montar_sumula_ao_vivo.dart';
import '../../shared/theme/app_colors.dart';
import '../../shared/theme/app_spacing.dart';
import '../../shared/theme/app_text_styles.dart';
import '../../shared/widgets/basicos.dart';

const _verdeEscuro = Color(0xFF0E3B24);

/// 4c · Página que o árbitro abre pelo link do WhatsApp: confere a súmula,
/// escreve as observações e assina. Não precisa de login.
class AssinaturaScreen extends StatelessWidget {
  final String codigo;
  const AssinaturaScreen({super.key, required this.codigo});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.fundo,
    body: SafeArea(
      child: StreamBuilder<PedidoAssinatura?>(
        stream: context.read<SumulaAoVivoRepository>().observarPedido(codigo.toUpperCase()),
        builder: (context, snap) {
          if (snap.hasError) {
            return const _Aviso(
              icone: Icons.link_off_rounded,
              titulo: 'Link inválido',
              texto: 'Este link de súmula não existe ou foi substituído. Peça um novo à '
                  'organização.',
            );
          }
          if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: AppColors.verde));
          }
          final p = snap.data;
          if (p == null) {
            return const _Aviso(
              icone: Icons.link_off_rounded,
              titulo: 'Link inválido',
              texto: 'Este link de súmula não existe ou foi substituído. Peça um novo à '
                  'organização.',
            );
          }
          if (p.assinado) {
            final em = p.assinadaEm!;
            return _Aviso(
              icone: Icons.verified_rounded,
              titulo: 'Súmula assinada',
              texto: '${p.titulo}\nAssinada por ${p.arbitroNome} em '
                  '${TextosSumulaAoVivo.dataDe(em)} às ${TextosSumulaAoVivo.horaDe(em)}.\n'
                  'Código de validação: ${p.codigo}\n\nObrigado!',
            );
          }
          if (p.expirado(DateTime.now())) {
            return const _Aviso(
              icone: Icons.timer_off_outlined,
              titulo: 'Link expirado',
              texto: 'O prazo para assinar esta súmula terminou. Peça um novo link à '
                  'organização.',
            );
          }
          return _Formulario(pedido: p);
        },
      ),
    ),
  );
}

class _Aviso extends StatelessWidget {
  final IconData icone;
  final String titulo;
  final String texto;
  const _Aviso({required this.icone, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 460),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icone, size: 56, color: AppColors.verde),
            const SizedBox(height: AppSpacing.md),
            Text(titulo, style: AppTextStyles.tituloTela, textAlign: TextAlign.center),
            const SizedBox(height: AppSpacing.sm),
            Text(texto, style: AppTextStyles.corpo, textAlign: TextAlign.center),
          ],
        ),
      ),
    ),
  );
}

class _Formulario extends StatefulWidget {
  final PedidoAssinatura pedido;
  const _Formulario({required this.pedido});

  @override
  State<_Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<_Formulario> {
  final _obs = TextEditingController();
  bool _confirmo = false;
  bool _enviando = false;

  PedidoAssinatura get p => widget.pedido;

  @override
  void dispose() {
    _obs.dispose();
    super.dispose();
  }

  Future<void> _assinar() async {
    final avisos = ScaffoldMessenger.of(context);
    setState(() => _enviando = true);
    try {
      await context.read<SumulaAoVivoRepository>().assinar(p.codigo, _obs.text.trim());
    } catch (_) {
      avisos.showSnackBar(
        const SnackBar(
          content: Text('Não foi possível assinar. Confira a internet e tente de novo.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final primeiro = p.arbitroNome.trim().split(RegExp(r'\s+')).first;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
          children: [
            Container(
              decoration: const BoxDecoration(color: _verdeEscuro, borderRadius: AppRadius.cartao),
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Súmula para assinatura',
                    style: AppTextStyles.pequeno.copyWith(color: const Color(0xFFBFE3CD)),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    p.titulo,
                    style: AppTextStyles.tituloSecao.copyWith(color: Colors.white, fontSize: 20),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    p.descricao,
                    style: AppTextStyles.pequeno.copyWith(color: const Color(0xFFBFE3CD)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Olá, $primeiro. Confira a súmula montada pela mesa. Se algo estiver errado, '
              'avise a organização antes de assinar.',
              style: AppTextStyles.corpo.copyWith(color: AppColors.tinta),
            ),
            const SizedBox(height: AppSpacing.md),
            Cartao(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Gols', style: AppTextStyles.nome),
                  if (p.gols.isEmpty) const Text('Nenhum.', style: AppTextStyles.corpo),
                  for (final g in p.gols) Text(g, style: AppTextStyles.corpo),
                  const SizedBox(height: AppSpacing.md),
                  const Text('Cartões e ocorrências', style: AppTextStyles.nome),
                  if (p.cartoes.isEmpty) const Text('Nenhum.', style: AppTextStyles.corpo),
                  for (final c in p.cartoes) Text(c, style: AppTextStyles.corpo),
                ],
              ),
            ),
            const TituloSecao('Observações da arbitragem'),
            TextField(
              controller: _obs,
              maxLines: 5,
              minLines: 3,
              maxLength: 2000,
              decoration: const InputDecoration(
                hintText: 'Opcional. Sai no fim da súmula em PDF.',
                border: OutlineInputBorder(borderRadius: AppRadius.botao),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _confirmo,
              activeColor: AppColors.verde,
              onChanged: (v) => setState(() => _confirmo = v ?? false),
              title: const Text(
                'Confirmo que esta súmula corresponde ao que aconteceu no jogo.',
                style: AppTextStyles.corpo,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            FilledButton(
              onPressed: _confirmo && !_enviando ? _assinar : null,
              child: const Text('Assinar e validar súmula'),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Link pessoal, enviado para o WhatsApp ${p.telefoneMascarado}. Depois de assinada, '
              'a súmula não muda mais.',
              textAlign: TextAlign.center,
              style: AppTextStyles.pequeno,
            ),
          ],
        ),
      ),
    );
  }
}
