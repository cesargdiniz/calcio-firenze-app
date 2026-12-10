import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:printing/printing.dart';

import '../../domain/entities/temporada.dart';
import '../../domain/usecases/calendario_geral.dart';
import '../../domain/usecases/montar_sumula_impressa.dart';
import 'calendario_pdf.dart';
import 'sumula_pdf.dart';
import 'sumula_ao_vivo_pdf.dart';
import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/usecases/montar_sumula_ao_vivo.dart';
import 'package:calcio_regras/calcio_regras.dart';

/// Entrega um PDF pronto a quem está usando o app (trocada por uma versão
/// que só guarda o arquivo nos testes).
abstract interface class SaidaPdf {
  Future<void> abrir(Uint8List bytes, String nomeArquivo);
}

/// No navegador, baixa o arquivo; no celular, abre o compartilhamento
/// (imprimir, salvar, enviar).
class SaidaPdfDoAparelho implements SaidaPdf {
  const SaidaPdfDoAparelho();

  @override
  Future<void> abrir(Uint8List bytes, String nomeArquivo) =>
      Printing.sharePdf(bytes: bytes, filename: nomeArquivo);
}

/// Gera a súmula de papel da partida e entrega o PDF.
Future<void> abrirSumulaPdf(BuildContext context, DadosTemporada dados, String partidaId) async {
  final saida = context.read<SaidaPdf>();
  final avisos = ScaffoldMessenger.of(context);
  try {
    final sumula = MontarSumulaImpressa()(dados, partidaId);
    final bytes = await gerarSumulaPdf(
      sumula,
      fonte: await rootBundle.load('assets/fonts/OpenSans-Regular.ttf'),
      fonteNegrito: await rootBundle.load('assets/fonts/OpenSans-SemiBold.ttf'),
    );
    await saida.abrir(bytes, sumula.nomeArquivo);
  } catch (_) {
    avisos.showSnackBar(const SnackBar(content: Text('Não foi possível gerar o PDF da súmula.')));
  }
}

/// Gera a súmula em PDF preenchida pela súmula ao vivo e entrega o PDF.
Future<void> abrirSumulaAoVivoPdf(
  BuildContext context,
  DadosTemporada dados,
  Partida partida,
  SumulaAoVivo aoVivo,
) async {
  final saida = context.read<SaidaPdf>();
  final avisos = ScaffoldMessenger.of(context);
  try {
    final sumula = montarSumulaAoVivoImpressa(dados, partida, aoVivo);
    final bytes = await gerarSumulaAoVivoPdf(
      sumula,
      fonte: await rootBundle.load('assets/fonts/OpenSans-Regular.ttf'),
      fonteNegrito: await rootBundle.load('assets/fonts/OpenSans-SemiBold.ttf'),
    );
    await saida.abrir(bytes, sumula.nomeArquivo);
  } catch (_) {
    avisos.showSnackBar(const SnackBar(content: Text('Não foi possível gerar o PDF da súmula.')));
  }
}

/// Gera o calendário anual (todas as categorias, no padrão visual do app) a
/// partir dos [eventos] e entrega o PDF.
Future<void> abrirCalendarioPdf(BuildContext context, List<JogoDoCalendario> eventos) async {
  final saida = context.read<SaidaPdf>();
  final avisos = ScaffoldMessenger.of(context);
  try {
    final bytes = await gerarCalendarioPdf(eventos, await RecursosCalendarioPdf.carregar());
    await saida.abrir(bytes, 'Calcio_Firenze_2027_Calendario.pdf');
  } catch (_) {
    avisos.showSnackBar(const SnackBar(content: Text('Não foi possível gerar o PDF do calendário.')));
  }
}
