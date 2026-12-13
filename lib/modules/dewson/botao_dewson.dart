import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../shared/theme/app_colors.dart';
import 'dewson_controller.dart';
import 'dewson_screen.dart';

/// Põe o botão "Pergunte ao Dewson" no canto de baixo do conteúdo de uma
/// área do app (acima da barra de abas no celular). Some se o app foi
/// publicado sem o Dewson.
class ComDewson extends StatelessWidget {
  final String perfil;
  final Widget child;
  const ComDewson({super.key, required this.perfil, required this.child});

  @override
  Widget build(BuildContext context) {
    final controller = context.read<DewsonController?>();
    if (controller == null || !controller.disponivel) return child;
    return Stack(
      children: [
        Positioned.fill(child: child),
        Positioned(right: 16, bottom: 16, child: BotaoDewson(perfil: perfil)),
      ],
    );
  }
}

class BotaoDewson extends StatelessWidget {
  final String perfil;
  const BotaoDewson({super.key, required this.perfil});

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: 'dewson-$perfil',
    onPressed: () => abrirDewson(context, perfil),
    backgroundColor: AppColors.verde,
    foregroundColor: Colors.white,
    icon: const SimboloDewsonInvertido(),
    label: const Text('Pergunte ao Dewson', style: TextStyle(fontFamily: 'Montserrat', fontWeight: FontWeight.w700, fontSize: 15)),
  );
}

/// Apito verde num círculo branco (dentro do botão verde).
class SimboloDewsonInvertido extends StatelessWidget {
  const SimboloDewsonInvertido({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 32,
    height: 32,
    decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
    child: const Icon(Icons.sports, color: AppColors.verde, size: 20),
  );
}
