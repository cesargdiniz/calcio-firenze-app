import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shared/theme/app_colors.dart';
import 'trevia_controller.dart';
import 'trevia_screen.dart';

/// Põe o botão redondo da Trev.ia sobre o conteúdo de uma área do app
/// (acima da barra de abas no celular). Dá para arrastá-lo: ao soltar, ele
/// encosta na lateral mais próxima, e o lugar fica guardado no aparelho.
/// Some se o app foi publicado sem a Trev.ia.
class ComTrevia extends StatefulWidget {
  final String perfil;
  final Widget child;
  const ComTrevia({super.key, required this.perfil, required this.child});

  @override
  State<ComTrevia> createState() => _ComTreviaState();
}

/// Lugar do botão: de que lado está e a altura, em fração da área (0 no
/// alto, 1 embaixo). Vale para todas as áreas do app.
class LugarBotaoTrevia {
  final bool esquerda;
  final double altura;
  const LugarBotaoTrevia({required this.esquerda, required this.altura});

  static const padrao = LugarBotaoTrevia(esquerda: false, altura: 1);
  static const _chave = 'trevia.botao';

  static LugarBotaoTrevia atual = padrao;
  static bool _lido = false;

  static Future<void> ler() async {
    if (_lido) return;
    _lido = true;
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString(_chave);
      if (v == null) return;
      final [lado, alt] = v.split(':');
      atual = LugarBotaoTrevia(esquerda: lado == 'e', altura: (double.tryParse(alt) ?? 1).clamp(0, 1));
    } catch (_) {
      // Sem acesso às preferências (testes, navegador restrito): fica o padrão.
    }
  }

  static Future<void> guardar(LugarBotaoTrevia l) async {
    atual = l;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_chave, '${l.esquerda ? 'e' : 'd'}:${l.altura.toStringAsFixed(3)}');
    } catch (_) {}
  }
}

class _ComTreviaState extends State<ComTrevia> {
  static const _margem = 12.0;

  /// Posição durante o arraste (canto de cima à esquerda do botão).
  Offset? _arrastando;

  @override
  void initState() {
    super.initState();
    LugarBotaoTrevia.ler().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.read<TreviaController?>();
    if (controller == null || !controller.disponivel) return widget.child;
    return LayoutBuilder(
      builder: (context, box) {
        const d = BotaoTrevia.diametro;
        final maxX = (box.maxWidth - d - _margem).clamp(_margem, double.infinity);
        final maxY = (box.maxHeight - d - _margem).clamp(_margem, double.infinity);
        final lugar = LugarBotaoTrevia.atual;
        final parado = Offset(
          lugar.esquerda ? _margem : maxX,
          _margem + (maxY - _margem) * lugar.altura,
        );
        final pos = _arrastando ?? parado;
        return Stack(
          children: [
            Positioned.fill(child: widget.child),
            AnimatedPositioned(
              duration: _arrastando == null ? const Duration(milliseconds: 220) : Duration.zero,
              curve: Curves.easeOutCubic,
              left: pos.dx,
              top: pos.dy,
              child: GestureDetector(
                onPanStart: (_) => setState(() => _arrastando = pos),
                onPanUpdate: (e) => setState(() {
                  final p = (_arrastando ?? pos) + e.delta;
                  _arrastando = Offset(p.dx.clamp(_margem, maxX), p.dy.clamp(_margem, maxY));
                }),
                onPanEnd: (_) {
                  final p = _arrastando ?? pos;
                  final esquerda = p.dx + d / 2 < box.maxWidth / 2;
                  final altura = maxY <= _margem ? 1.0 : (p.dy - _margem) / (maxY - _margem);
                  LugarBotaoTrevia.guardar(LugarBotaoTrevia(esquerda: esquerda, altura: altura.clamp(0, 1)));
                  setState(() => _arrastando = null);
                },
                child: BotaoTrevia(perfil: widget.perfil, arrastando: _arrastando != null),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Botão redondo verde: apito e "Trev.ia". Toque abre a conversa.
class BotaoTrevia extends StatelessWidget {
  static const diametro = 60.0;

  final String perfil;
  final bool arrastando;
  const BotaoTrevia({super.key, required this.perfil, this.arrastando = false});

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'Pergunte à Trev.ia',
    child: Semantics(
      button: true,
      label: 'Pergunte à Trev.ia. Arraste para mudar de lugar.',
      excludeSemantics: true,
      child: AnimatedScale(
        scale: arrastando ? 1.08 : 1,
        duration: const Duration(milliseconds: 120),
        child: Material(
          color: AppColors.verde,
          shape: const CircleBorder(side: BorderSide(color: Colors.white, width: 2)),
          elevation: arrastando ? 10 : 6,
          shadowColor: const Color(0x66000000),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => abrirTrevia(context, perfil),
            child: const SizedBox(
              width: diametro,
              height: diametro,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.sports, color: Colors.white, size: 22),
                  SizedBox(height: 1),
                  Text(
                    'Trev.ia',
                    style: TextStyle(
                      fontFamily: 'Montserrat',
                      fontWeight: FontWeight.w800,
                      fontSize: 11,
                      height: 1,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Apito verde num círculo branco.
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
