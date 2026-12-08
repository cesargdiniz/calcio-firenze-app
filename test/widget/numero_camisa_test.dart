import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_regras/calcio_regras.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

Usuario _conta(Papel papel) => Usuario(
  uid: 'u1',
  email: 'dirigente@exemplo.com',
  nome: 'Rafael Souza',
  vinculos: [
    Vinculo(
      temporadaId: 'master-2027',
      pessoaId: 'rafael-souza',
      timeId: 'SAM',
      papel: papel,
      status: StatusVinculo.aprovado,
    ),
  ],
);

void main() {
  testWidgets('dirigente muda o número da camisa de um atleta do time', (t) async {
    final gestao = await abrirApp(
      t,
      inicio: '/participante/time',
      sessao: const Sessao(uid: 'u1', email: 'dirigente@exemplo.com'),
      usuarios: {'u1': _conta(Papel.dirigente)},
    );
    List<Pessoa> sam() => [
      for (final p in gestao.temporada.dados.pessoas)
        if (p.timeId == 'SAM' && p.funcao == Funcao.atleta) p,
    ];
    final usados = {for (final p in sam()) p.numero};
    final livre = [for (var n = 99; n >= 1; n--) n].firstWhere((n) => !usados.contains(n));
    final ocupado = usados.whereType<int>().last;

    expect(find.text('Toque no número para mudar a camisa de um atleta.'), findsOneWidget);
    await t.tap(find.byIcon(Icons.edit_rounded).first);
    await t.pumpAndSettle();

    await t.enterText(find.byType(TextField), '100');
    await t.pump();
    expect(find.text('Use um número de 1 a 99.'), findsOneWidget);

    await t.enterText(find.byType(TextField), '$ocupado');
    await t.pump();
    final repetido = find.textContaining('O $ocupado já é de');
    final salvar = find.widgetWithText(FilledButton, 'Salvar');
    if (repetido.evaluate().isNotEmpty) {
      expect(t.widget<FilledButton>(salvar).onPressed, isNull);
    }

    await t.enterText(find.byType(TextField), '$livre');
    await t.pump();
    await t.tap(salvar);
    await t.pumpAndSettle();
    expect(sam().where((p) => p.numero == livre), hasLength(1));
    expect(find.textContaining('agora é o número $livre'), findsOneWidget);
  });

  testWidgets('atleta não muda números', (t) async {
    await abrirApp(
      t,
      inicio: '/participante/time',
      sessao: const Sessao(uid: 'u1', email: 'dirigente@exemplo.com'),
      usuarios: {'u1': _conta(Papel.atleta)},
    );
    expect(find.byIcon(Icons.edit_rounded), findsNothing);
  });
}
