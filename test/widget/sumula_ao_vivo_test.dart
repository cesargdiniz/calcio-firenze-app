import 'dart:math';

import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/data/memoria/memoria_sumula_ao_vivo_repository.dart';
import 'package:calcio_firenze/domain/entities/sumula_ao_vivo.dart';
import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/domain/usecases/gerar_calendario.dart';
import 'package:calcio_firenze/domain/usecases/montar_sumula_ao_vivo.dart';
import 'package:calcio_firenze/modules/organizacao/screens/sumula_ao_vivo_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'apoio.dart';

const _org = Sessao(uid: 'org1', email: 'cesar@exemplo.com');

/// Elencos de exemplo e o 1º turno sorteado, sem súmulas.
DadosTemporada _real() {
  final exemplo = montarTemporadaExemplo();
  return DadosTemporada(
    id: 'master-2027',
    nome: exemplo.nome,
    local: exemplo.local,
    times: exemplo.times,
    pessoas: exemplo.pessoas,
    partidas: const GerarCalendario()(
      turno: 1,
      times: [for (final t in exemplo.times) t.id],
      horarios: horariosMaster2027[1]!,
      sorteio: Random(1),
    ),
  );
}

Future<void> _tocar(WidgetTester tester, Finder alvo) async {
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => Cronometro.animar = false);

  testWidgets('mesa: presença, gol, fim, assinatura do árbitro e publicação', (tester) async {
    final dados = _real();
    final p = dados.partidas.first;
    final repo = MemoriaSumulaAoVivoRepository();
    final gestao = await abrirApp(
      tester,
      inicio: '/organizacao/jogos/${p.id}',
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
      aoVivo: repo,
    );

    await _tocar(tester, find.text('Súmula ao vivo'));
    expect(find.text('Presença'), findsOneWidget);

    final casa = atletasDoJogo(dados, p, p.mandanteId);
    final fora = atletasDoJogo(dados, p, p.visitanteId);
    for (final x in casa.take(4)) {
      await _tocar(tester, find.text('${x.numero ?? '–'} ${x.nome}'));
    }
    await _tocar(tester, find.textContaining('${dados.times.firstWhere((t) => t.id == p.visitanteId).nome} ·'));
    for (final x in fora.take(4)) {
      await _tocar(tester, find.text('${x.numero ?? '–'} ${x.nome}'));
    }
    expect(repo.atual(dados.id, p.id)!.presentes, hasLength(8));

    await _tocar(tester, find.text('Começar 1º tempo'));
    expect(repo.atual(dados.id, p.id)!.etapa, EtapaAoVivo.primeiroTempo);
    expect(find.text('AO VIVO · 1º tempo'), findsOneWidget);

    // Gol do mandante, pelo número do autor.
    await _tocar(tester, find.text('Gol').first);
    final autor = casa.first;
    await _tocar(
      tester,
      find.descendant(of: find.byType(BottomSheet), matching: find.text('${autor.numero ?? '–'}')),
    );
    final s1 = repo.atual(dados.id, p.id)!;
    expect(s1.golsMandante, 1);
    expect(s1.lances.single.pessoaId, autor.id);

    // Atleta que chegou depois.
    final atrasado = casa[5];
    await _tocar(tester, find.text('Chegou atleta'));
    await _tocar(
      tester,
      find.descendant(
        of: find.ancestor(of: find.text(atrasado.nome), matching: find.byType(Row)).first,
        matching: find.text('Chegou'),
      ),
    );
    expect(repo.atual(dados.id, p.id)!.presente(atrasado.id), isTrue);

    await _tocar(tester, find.text('Fim do 1º tempo'));
    await _tocar(tester, find.text('Começar 2º tempo'));
    await _tocar(tester, find.text('Fim de jogo'));
    await _tocar(
      tester,
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Fim de jogo')),
    );
    expect(repo.atual(dados.id, p.id)!.etapa, EtapaAoVivo.fim);

    await tester.enterText(find.widgetWithText(TextField, 'Nome do árbitro'), 'Rafael Lima');
    await tester.enterText(
      find.widgetWithText(TextField, 'WhatsApp do árbitro (com DDD)'),
      '(81) 98765-4321',
    );
    await tester.pumpAndSettle();
    await _tocar(tester, find.text('Enviar ao árbitro para assinar'));
    final codigo = repo.atual(dados.id, p.id)!.codigo!;
    expect(repo.pedidos[codigo]!.telefoneMascarado, '(81) 9••••-4321');
    expect(find.textContaining('Aguardando a assinatura de Rafael Lima'), findsOneWidget);

    await repo.assinar(codigo, 'Sem ocorrências.');
    await tester.pumpAndSettle();
    expect(find.textContaining('Assinada por Rafael Lima'), findsOneWidget);

    await _tocar(tester, find.text('Publicar resultado'));
    final publicada = gestao.temporada.dados.partidas.firstWhere((x) => x.id == p.id).sumula!;
    expect(publicada.golsMandante, 1);
    expect(publicada.observacoes, 'Sem ocorrências.');
    final final_ = repo.atual(dados.id, p.id)!;
    expect(final_.publicada, isTrue);
    expect(final_.assinatura!.codigo, codigo);
  });

  testWidgets('árbitro abre o link, escreve as observações e assina', (tester) async {
    final repo = MemoriaSumulaAoVivoRepository();
    final agora = DateTime.now();
    await repo.criarPedido(
      PedidoAssinatura(
        codigo: 'ABCDEFGH23',
        temporadaId: 'master-2027',
        partidaId: 'p1',
        arbitroNome: 'Rafael Lima',
        telefoneMascarado: '(81) 9••••-4321',
        titulo: 'Udinese 1 x 0 Benevento',
        descricao: 'Master · Rodada 1',
        gols: const ["4' 1ºT 15 Wendell (UDI)"],
        cartoes: const [],
        criadoEm: agora,
        expiraEm: agora.add(const Duration(hours: 48)),
      ),
    );
    await abrirApp(tester, inicio: '/s/ABCDEFGH23', aoVivo: repo);

    expect(find.text('Udinese 1 x 0 Benevento'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Chuva no 2º tempo.');
    await _tocar(tester, find.byType(Checkbox));
    await _tocar(tester, find.text('Assinar e validar súmula'));

    expect(repo.pedidos['ABCDEFGH23']!.assinado, isTrue);
    expect(repo.pedidos['ABCDEFGH23']!.observacoes, 'Chuva no 2º tempo.');
    expect(find.text('Súmula assinada'), findsOneWidget);
  });

  testWidgets('link inexistente avisa o árbitro', (tester) async {
    await abrirApp(tester, inicio: '/s/NAOEXISTE', aoVivo: MemoriaSumulaAoVivoRepository());
    expect(find.text('Link inválido'), findsOneWidget);
  });

  testWidgets('torcedor vê o placar ao vivo no jogo', (tester) async {
    final dados = _real();
    final p = dados.partidas.first;
    final autor = atletasDoJogo(dados, p, p.visitanteId).first;
    final repo = MemoriaSumulaAoVivoRepository();
    await repo.salvar(
      dados.id,
      SumulaAoVivo.nova(p).copiar(
        etapa: EtapaAoVivo.primeiroTempo,
        inicio1: DateTime.now(),
        presentes: {autor.id},
        lances: [
          LanceAoVivo(
            tipo: TipoLance.gol,
            pessoaId: autor.id,
            timeId: p.visitanteId,
            tempo: 1,
            minuto: 7,
          ),
        ],
      ),
    );
    await abrirApp(tester, inicio: '/torcedor/jogos/${p.id}', dados: dados, aoVivo: repo);

    expect(find.text('AO VIVO · 1º tempo'), findsOneWidget);
    expect(find.text('0 : 1'), findsOneWidget);
    expect(find.text("7' 1ºT"), findsOneWidget);
  });

  test('link do WhatsApp leva a mensagem e o link da súmula', () {
    final uri = linkWhatsApp(
      const ArbitroSumula(nome: 'Rafael Lima', telefone: '81987654321'),
      'Udinese 4 x 2 Benevento',
      'ABCDEFGH23',
    );
    expect(uri.host, 'wa.me');
    expect(uri.path, '/5581987654321');
    expect(uri.queryParameters['text'], contains('/#/s/ABCDEFGH23'));
    expect(uri.queryParameters['text'], startsWith('Calcio Firenze: Rafael,'));
  });

  test('código do link tem 10 caracteres sem letras ambíguas', () {
    final c = novoCodigoAssinatura(Random(3));
    expect(c, hasLength(10));
    expect(c, isNot(matches(RegExp('[01IO]'))));
  });
}
