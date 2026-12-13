import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/domain/entities/configuracao_ia.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/domain/repositories/configuracao_ia_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

const _org = Sessao(uid: 'org1', email: 'cesar@exemplo.com');

Finder get _lista => find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;

void main() {
  group('ConfiguracaoIa', () {
    test('tira o ID do link do Google Docs', () {
      expect(
        DocumentoIa.idDoGoogleDoc('https://docs.google.com/document/d/1Oh_7AXFMTNhMYDg1q_4xQ9aHZyg_o9QuEQT9zocV0rE/edit?usp=sharing'),
        '1Oh_7AXFMTNhMYDg1q_4xQ9aHZyg_o9QuEQT9zocV0rE',
      );
      expect(DocumentoIa.idDoGoogleDoc('https://exemplo.com/qualquer'), isNull);
    });

    test('limites de tamanho', () {
      expect(const ConfiguracaoIa(instrucoes: 'ok').problema, isNull);
      expect(ConfiguracaoIa(instrucoes: 'x' * 4001).problema, isNotNull);
      final grande = DocumentoIa(titulo: 'A', texto: 'x' * 30001);
      expect(ConfiguracaoIa(documentos: [grande]).problema, contains('30000'));
      final muitos = [for (var i = 0; i < 9; i++) DocumentoIa(titulo: '$i', texto: 'x')];
      expect(ConfiguracaoIa(documentos: muitos).problema, isNotNull);
    });
  });

  testWidgets('Organização grava instruções e documentos da Trev.ia', (t) async {
    final repo = MemoriaConfiguracaoIaRepository();
    await abrirApp(
      t,
      inicio: '/organizacao/gestao/ia',
      sessao: _org,
      organizacao: {'org1'},
      dados: montarTemporadaExemplo(demonstracao: false),
      configuracaoIa: repo,
    );
    expect(find.text('Configurações da IA'), findsWidgets);
    expect(find.textContaining('Tudo aqui é público'), findsOneWidget);

    await t.enterText(find.byType(TextField).first, 'Sempre lembre o prazo de 24 h para pagar cartões.');
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.text('Adicionar documento'), 200, scrollable: _lista);
    await t.ensureVisible(find.text('Adicionar documento'));
    await t.pumpAndSettle();
    await t.drag(_lista, const Offset(0, -120));
    await t.pumpAndSettle();
    await t.tap(find.text('Adicionar documento'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Título'), 'Locais');
    await t.enterText(find.widgetWithText(TextField, 'Texto'), 'Os jogos são no Campo Firenze.');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(find.text('Locais'), findsOneWidget);

    await t.scrollUntilVisible(find.text('Adicionar documento'), 200, scrollable: _lista);
    await t.ensureVisible(find.text('Adicionar documento'));
    await t.pumpAndSettle();
    await t.drag(_lista, const Offset(0, -120));
    await t.pumpAndSettle();
    await t.tap(find.text('Adicionar documento'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Título'), 'FAQ');
    await t.tap(find.text('Google Docs'));
    await t.pumpAndSettle();
    await t.enterText(find.widgetWithText(TextField, 'Link do documento'), 'https://exemplo.com/nao-e-doc');
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();
    expect(find.text('Cole o link de um documento do Google Docs.'), findsOneWidget);
    await t.enterText(
      find.widgetWithText(TextField, 'Link do documento'),
      'https://docs.google.com/document/d/1AbCdEfGhIjKlMnOpQrStUvWxYz0123456789/edit',
    );
    await t.tap(find.text('Confirmar'));
    await t.pumpAndSettle();

    await t.scrollUntilVisible(find.text('Salvar configurações'), 200, scrollable: _lista);
    await t.ensureVisible(find.text('Salvar configurações'));
    await t.pumpAndSettle();
    await t.drag(_lista, const Offset(0, -120));
    await t.pumpAndSettle();
    await t.tap(find.text('Salvar configurações'));
    await t.pumpAndSettle();

    final salvo = await repo.observar('master-2027').first;
    expect(salvo.instrucoes, contains('24 h'));
    expect(salvo.documentos.map((d) => d.titulo), ['Locais', 'FAQ']);
    expect(salvo.documentos.last.googleDoc, '1AbCdEfGhIjKlMnOpQrStUvWxYz0123456789');
  });

  testWidgets('Gestão mostra a entrada das Configurações da IA', (t) async {
    await abrirApp(
      t,
      inicio: '/organizacao/gestao',
      sessao: _org,
      organizacao: {'org1'},
      dados: montarTemporadaExemplo(demonstracao: false),
    );
    await t.scrollUntilVisible(find.text('Configurações da IA'), 200, scrollable: _lista);
    expect(find.text('Configurações da IA'), findsOneWidget);
  });
}
