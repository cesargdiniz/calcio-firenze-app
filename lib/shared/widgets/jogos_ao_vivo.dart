import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/sumula_ao_vivo_repository.dart';

/// Jogos da categoria com súmula ao vivo em andamento, para o placar dos
/// cartões de jogo acompanhar o que a mesa registra.
class JogosAoVivo extends StatefulWidget {
  final SumulaAoVivoRepository repositorio;

  /// Categoria escolhida; nula antes da escolha (não ouve nada).
  final String? temporadaId;
  final Widget child;

  const JogosAoVivo({
    super.key,
    required this.repositorio,
    required this.temporadaId,
    required this.child,
  });

  /// Súmula ao vivo do jogo, se estiver em andamento (fora da presença).
  static SumulaAoVivo? de(BuildContext context, String partidaId) {
    final s = context.dependOnInheritedWidgetOfExactType<_Escopo>()?.porJogo[partidaId];
    return s == null || s.etapa == EtapaAoVivo.presenca ? null : s;
  }

  /// Todos os jogos em andamento agora (sem criar dependência de rebuild).
  static List<SumulaAoVivo> emAndamento(BuildContext context) => [
    for (final s in context.getInheritedWidgetOfExactType<_Escopo>()?.porJogo.values ?? const <SumulaAoVivo>[])
      if (s.etapa != EtapaAoVivo.presenca && s.etapa != EtapaAoVivo.fim) s,
  ];

  @override
  State<JogosAoVivo> createState() => _JogosAoVivoState();
}

class _JogosAoVivoState extends State<JogosAoVivo> {
  StreamSubscription<List<SumulaAoVivo>>? _sub;
  Map<String, SumulaAoVivo> _porJogo = const {};

  @override
  void initState() {
    super.initState();
    _ouvir();
  }

  @override
  void didUpdateWidget(JogosAoVivo antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.temporadaId != widget.temporadaId || antigo.repositorio != widget.repositorio) {
      _ouvir();
    }
  }

  void _ouvir() {
    _sub?.cancel();
    _porJogo = const {};
    final t = widget.temporadaId;
    if (t == null) return;
    _sub = widget.repositorio.observarEmAndamento(t).listen(
      (l) => setState(() => _porJogo = {for (final s in l) s.partidaId: s}),
      // Sem o ao vivo, os cartões seguem mostrando só o agendado.
      onError: (Object _) {},
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _Escopo(porJogo: _porJogo, child: widget.child);
}

class _Escopo extends InheritedWidget {
  final Map<String, SumulaAoVivo> porJogo;
  const _Escopo({required this.porJogo, required super.child});

  @override
  bool updateShouldNotify(_Escopo antigo) => antigo.porJogo != porJogo;
}

/// "AO VIVO · 1º tempo", "Intervalo" ou "Fim de jogo".
String seloAoVivo(SumulaAoVivo s) => switch (s.etapa) {
  EtapaAoVivo.primeiroTempo => 'AO VIVO · 1º tempo',
  EtapaAoVivo.segundoTempo => 'AO VIVO · 2º tempo',
  EtapaAoVivo.intervalo => 'Intervalo',
  _ => 'Fim de jogo',
};
