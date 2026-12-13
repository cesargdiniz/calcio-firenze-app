import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/theme/app_colors.dart';
import 'trevia_controller.dart';
import 'trevia_screen.dart';

/// Põe o botão "Pergunte à Trev.ia" no canto de baixo do conteúdo de uma
/// área do app (acima da barra de abas no celular). Some se o app foi
/// publicado sem a Trev.ia.
class ComTrevia extends StatelessWidget {
  final String perfil;
  final Widget child;
  const ComTrevia({super.key, required this.perfil, required this.child});

  @override
  Widget build(BuildContext context) {
    final controller = context.read<TreviaController?>();
    if (controller == null || !controller.disponivel) return child;
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(right: 16, bottom: 16, child: BotaoTrevia(perfil: perfil)),
      ],
    );
  }
}

class BotaoTrevia extends StatelessWidget {
  final String perfil;
  const BotaoTrevia({super.key, required this.perfil});

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: 'trevia-$perfil',
    onPressed: () => abrirTrevia(context, perfil),
    backgroundColor: AppColors.verde,
    foregroundColor: Colors.white,
    icon: const SimboloTreviaInvertido(),
    label: const Text('Pergunte à Trev.ia', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15)),
  );
}

/// Apito verde num círculo branco (dentro do botão verde).
class SimboloTreviaInvertido extends StatelessWidget {
  const SimboloTreviaInvertido({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
    child: const Icon(Icons.sports, color: AppColors.verde, size: 20),
  );
}
