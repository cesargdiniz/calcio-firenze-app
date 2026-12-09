import 'dart:io';

import 'package:calcio_firenze/domain/entities/categoria.dart';
import 'package:calcio_firenze/shared/widgets/livro_de_regras.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fluxo_torcedor_test.dart' show abrirComoTorcedor;

void main() {
  test('o Master tem o livro de regras publicado no site', () {
    expect(urlLivroDeRegras(Categoria.master), endsWith('/regulamento/master-2027.pdf'));
    expect(File('site/regulamento/master-2027.pdf').existsSync(), isTrue);
    expect(urlLivroDeRegras(Categoria.livre), isNull);
  });

  testWidgets('torcedor vê o livro de regras no Início', (t) async {
    await abrirComoTorcedor(t);
    await t.scrollUntilVisible(find.text('Livro de regras 2027'), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('Regulamento do Master · PDF'), findsOneWidget);
  });
}
