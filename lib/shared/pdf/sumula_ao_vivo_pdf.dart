import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/usecases/montar_sumula_ao_vivo.dart';

const _linha = 0.8;
const _negrito = pw.TextStyle(fontWeight: pw.FontWeight.bold);
const _cinza = PdfColors.grey600;

/// Súmula em PDF gerada pela súmula ao vivo: cabeçalho, elencos com a
/// presença e os cartões, gols, ocorrências, melhor da partida, observações
/// do árbitro e, por último, a assinatura digital. Se não couber numa página,
/// ganha outras; o quadro da assinatura nunca se divide.
Future<Uint8List> gerarSumulaAoVivoPdf(
  SumulaAoVivoImpressa s, {
  required ByteData fonte,
  required ByteData fonteNegrito,
}) {
  final normal = pw.Font.ttf(fonte);
  final negrito = pw.Font.ttf(fonteNegrito);
  final doc = pw.Document(
    title: 'Súmula ${s.mandante.nome} x ${s.visitante.nome}',
    author: 'Calcio Firenze',
    theme: pw.ThemeData.withFont(base: normal, bold: negrito).copyWith(
      defaultTextStyle: pw.TextStyle(font: normal, fontBold: negrito, fontSize: 9),
    ),
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(28, 28, 28, 24),
      footer: (context) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 6),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'P = presente · C = chegou depois · nome riscado = suspenso ou impedido',
              style: const pw.TextStyle(fontSize: 7, color: _cinza),
            ),
            pw.Text(
              'Gerada pela súmula ao vivo · Calcio Firenze · '
              'Página ${context.pageNumber} de ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 7, color: _cinza),
            ),
          ],
        ),
      ),
      build: (context) => [
        _cabecalho(s),
        pw.SizedBox(height: 6),
        _agenda(s),
        pw.SizedBox(height: 8),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(child: _time(s.mandante)),
            pw.SizedBox(width: 8),
            pw.Expanded(child: _time(s.visitante)),
          ],
        ),
        pw.SizedBox(height: 8),
        _quadro(
          'GOLS',
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: _golsDoTime(s.mandante)),
              pw.SizedBox(width: 8),
              pw.Expanded(child: _golsDoTime(s.visitante)),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        _quadro(
          'CARTÕES E OCORRÊNCIAS',
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (s.ocorrencias.isEmpty) pw.Text('Nenhuma.'),
              for (final o in s.ocorrencias) pw.Text(o),
            ],
          ),
        ),
        pw.SizedBox(height: 6),
        pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(width: _linha)),
          padding: const pw.EdgeInsets.all(6),
          child: _campo('Melhor da partida:', s.melhor ?? ''),
        ),
        pw.SizedBox(height: 10),
        pw.Text('OBSERVAÇÕES DA ARBITRAGEM', style: _negrito),
        pw.SizedBox(height: 3),
        pw.Paragraph(
          text: s.observacoes ?? 'Sem observações.',
          style: const pw.TextStyle(lineSpacing: 2),
        ),
        pw.SizedBox(height: 10),
        _assinatura(s),
      ],
    ),
  );
  return doc.save();
}

pw.Widget _campo(String rotulo, String valor) => pw.RichText(
  text: pw.TextSpan(
    children: [
      pw.TextSpan(text: '$rotulo ', style: _negrito),
      pw.TextSpan(text: valor),
    ],
  ),
);

pw.Widget _celula(pw.Widget child, {pw.Alignment alinhamento = pw.Alignment.centerLeft}) =>
    pw.Container(
      alignment: alinhamento,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      child: child,
    );

pw.Widget _cabecalho(SumulaAoVivoImpressa s) => pw.Table(
  border: pw.TableBorder.all(width: _linha),
  children: [
    pw.TableRow(
      children: [
        _celula(_campo('Competição:', s.competicao)),
        _celula(_campo('Categoria:', s.categoria)),
        _celula(_campo('Fase:', s.fase)),
        _celula(_campo('Rodada:', s.rodada ?? '')),
      ],
    ),
  ],
);

pw.Widget _agenda(SumulaAoVivoImpressa s) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.stretch,
  children: [
    pw.Container(
      decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2)),
      padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      child: pw.Row(
        children: [
          pw.Expanded(
            child: pw.Text(s.mandante.nome, style: _negrito.copyWith(fontSize: 13)),
          ),
          pw.Text(
            '${s.mandante.gols}  X  ${s.visitante.gols}',
            style: _negrito.copyWith(fontSize: 16),
          ),
          pw.Expanded(
            child: pw.Text(
              s.visitante.nome,
              textAlign: pw.TextAlign.right,
              style: _negrito.copyWith(fontSize: 13),
            ),
          ),
        ],
      ),
    ),
    pw.Table(
      border: pw.TableBorder.all(width: _linha),
      children: [
        pw.TableRow(
          children: [
            _celula(_campo('Local:', s.local)),
            _celula(_campo('Data:', s.data)),
            _celula(_campo('Horário:', s.horario)),
          ],
        ),
        pw.TableRow(
          children: [
            _celula(_campo('Árbitro:', s.arbitro ?? '')),
            _celula(_campo('1º tempo:', s.primeiroTempo ?? '')),
            _celula(_campo('2º tempo:', s.segundoTempo ?? '')),
          ],
        ),
      ],
    ),
  ],
);

pw.Widget _time(TimeAoVivoImpresso t) {
  pw.Widget centro(String texto, {bool negrito = false}) => _celula(
    pw.Text(texto, style: negrito ? _negrito : null),
    alinhamento: pw.Alignment.center,
  );
  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(width: _linha)),
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: pw.Row(
          children: [
            pw.Expanded(child: pw.Text(t.nome, style: _negrito)),
            pw.Text('Gols: ${t.gols}', style: _negrito),
          ],
        ),
      ),
      pw.Table(
        border: pw.TableBorder.all(width: _linha),
        columnWidths: const {
          0: pw.FixedColumnWidth(22),
          1: pw.FlexColumnWidth(),
          2: pw.FixedColumnWidth(30),
          3: pw.FixedColumnWidth(22),
          4: pw.FixedColumnWidth(22),
        },
        children: [
          pw.TableRow(
            children: [
              centro('Nº', negrito: true),
              _celula(pw.Text('Jogadores', style: _negrito)),
              centro('Pres.', negrito: true),
              centro('Am', negrito: true),
              centro('Ver', negrito: true),
            ],
          ),
          for (final j in t.linhas)
            pw.TableRow(
              children: [
                centro(j.numero == null ? '' : '${j.numero}'),
                _celula(
                  pw.Text(
                    j.nome,
                    maxLines: 1,
                    style: j.fora
                        ? const pw.TextStyle(
                            decoration: pw.TextDecoration.lineThrough,
                            color: _cinza,
                          )
                        : null,
                  ),
                ),
                centro(j.presenca, negrito: true),
                centro('X' * j.amarelos, negrito: true),
                centro(j.vermelho ? 'X' : '', negrito: true),
              ],
            ),
        ],
      ),
    ],
  );
}

pw.Widget _golsDoTime(TimeAoVivoImpresso t) => pw.Column(
  crossAxisAlignment: pw.CrossAxisAlignment.start,
  children: [
    pw.Text('${t.nome}:', style: _negrito),
    if (t.golsTexto.isEmpty) pw.Text('—'),
    for (final g in t.golsTexto) pw.Text(g),
  ],
);

pw.Widget _quadro(String titulo, pw.Widget conteudo) => pw.Container(
  decoration: pw.BoxDecoration(border: pw.Border.all(width: _linha)),
  child: pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    children: [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(width: _linha)),
        ),
        child: pw.Text(titulo, style: _negrito),
      ),
      pw.Padding(padding: const pw.EdgeInsets.all(6), child: conteudo),
    ],
  ),
);

/// Último campo da súmula; um widget só, para não se dividir entre páginas.
pw.Widget _assinatura(SumulaAoVivoImpressa s) {
  final a = s.assinatura;
  return pw.Container(
    decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2)),
    padding: const pw.EdgeInsets.all(8),
    child: pw.Row(
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text('ASSINATURA DIGITAL DO ÁRBITRO', style: _negrito),
              pw.SizedBox(height: 2),
              pw.Text(
                a == null
                    ? 'Aguardando a assinatura do árbitro.'
                    : 'Assinada por ${a.nome} em ${TextosSumulaAoVivo.dataDe(a.assinadaEm)} às '
                          '${TextosSumulaAoVivo.horaDe(a.assinadaEm)}, pelo link enviado ao '
                          'WhatsApp ${a.telefoneMascarado}.',
              ),
            ],
          ),
        ),
        if (a != null) ...[
          pw.SizedBox(width: 10),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text('Código de validação', style: const pw.TextStyle(fontSize: 7)),
              pw.Text(a.codigo, style: _negrito.copyWith(fontSize: 11, letterSpacing: 1)),
            ],
          ),
        ],
      ],
    ),
  );
}
