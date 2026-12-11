// Gera uma imagem de cada tela do app, com os dados de exemplo.
//
// Não roda no `flutter test` comum (o nome não termina em _test). Para gerar:
//
//   flutter test test/galeria/galeria_telas.dart --update-goldens
//
// As imagens saem em test/galeria/telas/.
import 'dart:io';

import 'package:calcio_firenze/app/app.dart';
import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/data/memoria/memoria_repositories.dart';
import 'package:calcio_firenze/domain/entities/categoria.dart';
import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/domain/repositories/push_repository.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_firenze/domain/usecases/montar_situacao.dart';
import 'package:calcio_firenze/domain/usecases/montar_sumula_impressa.dart';
import 'package:calcio_firenze/domain/usecases/calendario_geral.dart';
import 'package:calcio_firenze/domain/usecases/gerar_calendario.dart';
import 'package:calcio_firenze/shared/pdf/calendario_pdf.dart';
import 'package:calcio_firenze/shared/pdf/sumula_pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:calcio_firenze/modules/torcedor/screens/time_screen.dart';
import 'package:calcio_firenze/shared/layout/tela_larga.dart';
import 'package:calcio_firenze/data/memoria/memoria_sumula_ao_vivo_repository.dart';
import 'package:calcio_firenze/domain/entities/sumula_ao_vivo.dart';
import 'package:calcio_firenze/domain/usecases/montar_sumula_ao_vivo.dart';
import 'package:calcio_firenze/modules/organizacao/screens/sumula_ao_vivo_screen.dart';

/// Tamanho da tela capturada. O padrão é um celular comum, a 2x. Para as
/// capturas da App Store (iPhone de 6,9", 1320 × 2868):
///
///   flutter test test/galeria/galeria_telas.dart --update-goldens \
///     --dart-define=TELA_LARGURA=440 --dart-define=TELA_ALTURA=956 --dart-define=TELA_DENSIDADE=3
const double _largura = int.fromEnvironment('TELA_LARGURA', defaultValue: 414) + 0.0;
const double _altura = int.fromEnvironment('TELA_ALTURA', defaultValue: 896) + 0.0;
const double _densidade = int.fromEnvironment('TELA_DENSIDADE', defaultValue: 2) + 0.0;

const _org = Sessao(uid: 'org1', email: 'cesar@exemplo.com');
const _rafael = Sessao(uid: 'u1', email: 'rafael@exemplo.com');

Usuario _usuario(StatusVinculo status, {String uid = 'u1'}) => Usuario(
  uid: uid,
  email: 'rafael@exemplo.com',
  nome: 'Rafael Souza',
  vinculos: [Vinculo(
    temporadaId: 'master-2027',
    pessoaId: 'rafael-souza',
    timeId: 'SAM',
    papel: Papel.atleta,
    status: status,
  )],
);

/// A temporada de exemplo como se fosse a real (elencos importados, três
/// rodadas jogadas), para mostrar as telas da Organização liberadas.
DadosTemporada _real() {
  final e = montarTemporadaExemplo();
  return DadosTemporada(
    id: e.id,
    nome: e.nome,
    local: e.local,
    times: e.times,
    pessoas: e.pessoas,
    partidas: e.partidas,
    decisoes: e.decisoes,
    relogio: e.relogio,
    patrocinador: 'CASA ASSIS',
  );
}

Future<void> _carregarFontes() async {
  Future<void> familia(String nome, List<String> arquivos) async {
    final fontes = FontLoader(nome);
    for (final caminho in arquivos) {
      fontes.addFont(
        File(caminho).readAsBytes().then((b) => ByteData.view(Uint8List.fromList(b).buffer)),
      );
    }
    await fontes.load();
  }

  await familia('Montserrat', [
    'assets/fonts/Montserrat-SemiBold.ttf',
    'assets/fonts/Montserrat-Bold.ttf',
    'assets/fonts/Montserrat-ExtraBold.ttf',
  ]);
  await familia('OpenSans', [
    'assets/fonts/OpenSans-Regular.ttf',
    'assets/fonts/OpenSans-SemiBold.ttf',
  ]);

  // Ícones do Material: ficam dentro do SDK do Flutter.
  const relativo = 'bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final candidatos = <String>[
    if (Platform.environment['FLUTTER_ROOT'] case final raiz?) '$raiz/$relativo',
  ];
  var pasta = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 8; i++) {
    candidatos.add('${pasta.path}/$relativo');
    pasta = pasta.parent;
  }
  final icones = candidatos.where((c) => File(c).existsSync()).firstOrNull;
  if (icones != null) await familia('MaterialIcons', [icones]);
}

Future<MemoriaGestaoRepository> _abrir(
  WidgetTester tester,
  String rota, {
  Sessao? sessao,
  Map<String, Usuario>? usuarios,
  Set<String> organizacao = const {},
  DadosTemporada? dados,
  bool assentar = true,
  String? categoria = 'master-2027',
  Map<String, List<Categoria>>? organizacaoPorCategoria,
  PushRepository push = const PushDesligado(),
  MemoriaSumulaAoVivoRepository? aoVivo,
}) async {
  tester.view.physicalSize = const Size(_largura * _densidade, _altura * _densidade);
  tester.view.devicePixelRatio = _densidade;
  addTearDown(tester.view.reset);

  final repoUsuarios = MemoriaUsuarioRepository(usuarios);
  final temporada = MemoriaTemporadaRepository(
    dados ?? montarTemporadaExemplo(demonstracao: false),
  );
  final gestao = MemoriaGestaoRepository(repoUsuarios, temporada);
  DateTime agora() => TemporadaExemploRepository.agora;
  await tester.pumpWidget(
    CalcioApp(
      temporada: temporada,
      auth: MemoriaAuthRepository(sessao: sessao),
      usuarios: repoUsuarios,
      organizacao: MemoriaOrganizacaoRepository(organizacao, organizacaoPorCategoria),
      gestao: gestao,
      montarPainel: MontarPainel(agora: agora),
      montarSituacao: MontarSituacao(agora: agora),
      preferencias: MemoriaPreferencias(categoria),
      push: push,
      aoVivo: aoVivo,
      initialLocation: rota,
    ),
  );
  if (assentar) await tester.pumpAndSettle();
  return gestao;
}

Future<void> _capturar(WidgetTester tester, String nome) async {
  // Imagens (logo, arte da abertura) só aparecem na captura depois de
  // decodificadas, o que precisa de tempo real e não do relógio do teste.
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate().toList()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await tester.pump();
  await expectLater(find.byType(CalcioApp), matchesGoldenFile('telas/$nome.png'));
}

/// Rola a lista principal para mostrar a continuação de uma tela longa.
Future<void> _rolar(WidgetTester tester, [double distancia = 640]) async {
  await tester.drag(find.byType(Scrollable).first, Offset(0, -distancia));
  await tester.pumpAndSettle();
}

/// Aciona o chip, botão ou linha que contém o texto.
Future<void> _tocar(WidgetTester tester, String texto) async {
  final alvo = find.text(texto).first;
  await tester.ensureVisible(alvo);
  await tester.pumpAndSettle();
  await tester.tap(alvo, warnIfMissed: false);
  await tester.pumpAndSettle();
}

void _tela(String nome, Future<void> Function(WidgetTester tester) corpo) {
  testWidgets(nome, (tester) async {
    // Por padrão os testes trocam as sombras por contornos pretos.
    debugDisableShadows = false;
    try {
      await corpo(tester);
    } finally {
      debugDisableShadows = true;
    }
  });
}

/// Capturas no layout de computador (o site em janela larga):
///
///   flutter test test/galeria/galeria_telas.dart --update-goldens \
///     --dart-define=TELA_COMPUTADOR=true --dart-define=TELA_LARGURA=1440 \
///     --dart-define=TELA_ALTURA=900 --dart-define=TELA_DENSIDADE=1
const bool _computador = bool.fromEnvironment('TELA_COMPUTADOR');

void main() {
  setUpAll(_carregarFontes);
  if (_computador) TelaLarga.forcar = true;

  final exemplo = montarTemporadaExemplo();
  final encerrado = exemplo.partidas.where((p) => p.encerrada).last;
  final agendado = exemplo.partidas.where((p) => !p.encerrada).first;
  final comCartoes = exemplo.partidas.where((p) => (p.sumula?.cartoes.length ?? 0) > 1).first;

  testWidgets('súmula em PDF (em branco e encerrada)', (t) async {
    await t.runAsync(() async {
      ByteData fonte(String nome) =>
          ByteData.sublistView(File('assets/fonts/$nome.ttf').readAsBytesSync());
      final montar = MontarSumulaImpressa(agora: () => TemporadaExemploRepository.agora);
      final proximoDoComo = exemplo.partidas.firstWhere((p) => !p.encerrada && p.envolve('COM'));
      for (final (nome, partida) in [
        ('sumula_em_branco', proximoDoComo),
        ('sumula_encerrada', comCartoes),
      ]) {
        final bytes = await gerarSumulaPdf(
          montar(_real(), partida.id),
          fonte: fonte('OpenSans-Regular'),
          fonteNegrito: fonte('OpenSans-SemiBold'),
        );
        File('test/galeria/telas/$nome.pdf')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
      }
    });
  });

  testWidgets('calendário anual em PDF', (t) async {
    await t.runAsync(() async {
      pw.Font fonte(String nome) =>
          pw.Font.ttf(ByteData.sublistView(File('assets/fonts/$nome.ttf').readAsBytesSync()));
      final eventos = montarCalendarioGeral({
        // Draft-1 da arte oficial; o Draft-2 ainda não tem data.
        Categoria.master: DadosCalendario(drafts: {1: DateTime(2026, 12, 3)}),
      });
      final bytes = await gerarCalendarioPdf(
        eventos,
        RecursosCalendarioPdf(
          titulo: fonte('Montserrat-ExtraBold'),
          texto: fonte('OpenSans-Regular'),
          textoNegrito: fonte('OpenSans-SemiBold'),
          logo: pw.MemoryImage(File('assets/images/logo.png').readAsBytesSync()),
        ),
      );
      File('test/galeria/telas/calendario_anual.pdf')
        ..createSync(recursive: true)
        ..writeAsBytesSync(bytes);
    });
  });

  group('Entrada', () {
    _tela('01 splash', (t) async {
      await _abrir(t, '/', assentar: false);
      // No meio da entrada das faixas e depois com tudo no lugar.
      await t.pump();
      await t.pump(const Duration(milliseconds: 450));
      await _capturar(t, '01_splash_entrando');
      await t.pump(const Duration(milliseconds: 1250));
      await _capturar(t, '01_splash');
      await t.pumpAndSettle();
    });
    _tela('02 como você quer entrar', (t) async {
      await _abrir(t, '/entrar');
      await _capturar(t, '02_entrar');
    });
  });

  group('Calendário completo', () {
    _tela('05b calendário de todas as categorias', (t) async {
      await _abrir(t, '/calendario');
      await _capturar(t, '05b_calendario_completo');
    });
    _tela('05c calendário filtrado', (t) async {
      await _abrir(t, '/calendario');
      await t.tap(find.text('Livre').first);
      await t.pumpAndSettle();
      await _capturar(t, '05c_calendario_livre');
    });
    _tela('05r rearranjar calendário (superconta)', (t) async {
      const superconta = Sessao(uid: 'org1', email: 'cesargdiniz@gmail.com');
      await _abrir(t, '/organizacao/gestao', sessao: superconta, organizacao: {'org1'});
      await _capturar(t, '05r_gestao_superconta');
    });
    _tela('05s rearranjar calendário arrastando', (t) async {
      const superconta = Sessao(uid: 'org1', email: 'cesargdiniz@gmail.com');
      // Turnos ainda não sorteados: as etiquetas mostram as datas oficiais.
      await _abrir(
        t,
        '/calendario/rearranjar',
        sessao: superconta,
        organizacao: {'org1'},
        dados: montarTemporadaExemplo(),
      );
      await _capturar(t, '05s_rearranjar_calendario');
      // Arrastando a abertura do Master (sexta 22/01) para a segunda 25/01.
      final gesto = await t.startGesture(t.getCenter(find.text('M 2').first));
      await t.pump();
      await gesto.moveBy(const Offset(10, 10));
      await t.pump();
      await gesto.moveTo(t.getCenter(find.text('25').first));
      await t.pump();
      await _capturar(t, '05t_rearranjar_arrastando');
      await gesto.up();
      await t.pumpAndSettle();
      await _capturar(t, '05u_rearranjar_solto');
      AjustesCalendario.definir(const {});
    });
    _tela('05v rearranjar: quatro meses e desmembrar', (t) async {
      const superconta = Sessao(uid: 'org1', email: 'cesargdiniz@gmail.com');
      await _abrir(
        t,
        '/calendario/rearranjar',
        sessao: superconta,
        organizacao: {'org1'},
        dados: montarTemporadaExemplo(),
      );
      await t.ensureVisible(find.text('M 3').last);
      await t.pumpAndSettle();
      await t.tap(find.text('M 3').last);
      await t.pumpAndSettle();
      await _capturar(t, '05v_rearranjar_dia');
      await t.tap(find.text('Desmembrar'));
      await t.pumpAndSettle();
      await _rolar(t, 380);
      await _capturar(t, '05w_rearranjar_desmembrado');
      await t.ensureVisible(find.byTooltip('Ver mais 2 meses'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Ver mais 2 meses'));
      await t.pumpAndSettle();
      await _rolar(t, 500);
      await _capturar(t, '05x_rearranjar_quatro_meses');
    });
  });

  group('Compartilhar', () {
    _tela('08h compartilhar classificação', (t) async {
      await _abrir(t, '/torcedor/tabela');
      await t.tap(find.byKey(const Key('compartilhar')));
      await t.pumpAndSettle();
      await _capturar(t, '08h_compartilhar_classificacao');
    });
  });

  group('Categorias', () {
    _tela('02b escolher categoria', (t) async {
      await _abrir(t, '/torcedor', categoria: null);
      await _capturar(t, '02b_escolher_categoria');
    });
    _tela('02c trocar categoria', (t) async {
      await _abrir(t, '/torcedor');
      await t.tap(find.byKey(const Key('seletor-categoria')));
      await t.pumpAndSettle();
      await _capturar(t, '02c_trocar_categoria');
    });
    _tela('02d categoria sem calendário', (t) async {
      await _abrir(t, '/torcedor', categoria: 'livre-2027');
      await _capturar(t, '02d_livre_sem_calendario');
    });
    _tela('02e organização de uma categoria', (t) async {
      await _abrir(
        t,
        '/organizacao/gestao/times',
        sessao: _org,
        categoria: 'livre-2027',
        organizacaoPorCategoria: {
          'org1': [Categoria.livre],
        },
      );
      await _capturar(t, '02e_org_livre_times');
    });
  });

  group('Torcedor', () {
    _tela('03p pedido de notificações', (t) async {
      await _abrir(t, '/torcedor', push: _PushPerguntando());
      await _capturar(t, '03p_pedido_notificacoes');
    });
    _tela('05L livre jogos sorteados', (t) async {
      await _abrir(
        t,
        '/torcedor/jogos',
        categoria: 'livre-2027',
        dados: montarCategoriaSorteada(Categoria.livre, demonstracao: false),
      );
      await _capturar(t, '05L_livre_jogos_1t');
      await t.tap(find.byKey(const Key('seletor-fase')));
      await t.pumpAndSettle();
      await _capturar(t, '05L_livre_menu_fases');
      await _tocar(t, 'Eliminatórias T1');
      await _capturar(t, '05L_livre_eliminatorias_1t');
    });
    _tela('05S super master jogos sorteados', (t) async {
      await _abrir(
        t,
        '/torcedor/jogos',
        categoria: 'super-master-2027',
        dados: montarCategoriaSorteada(Categoria.superMaster, demonstracao: false),
      );
      await _capturar(t, '05S_super_master_jogos_1t');
    });
    _tela('08t tela do time', (t) async {
      await _abrir(t, '/torcedor/tabela');
      await t.tap(find.byType(EscudoClicavel).first);
      await t.pumpAndSettle();
      await _capturar(t, '08t_tela_do_time');
    });
    _tela('05p jogos por time', (t) async {
      await _abrir(t, '/torcedor/jogos');
      await _tocar(t, 'Por time');
      await _capturar(t, '05o_jogos_por_time_escolher');
      await t.tap(find.byKey(const ValueKey('time-SAM')));
      await t.pumpAndSettle();
      await _capturar(t, '05p_jogos_por_time');
      await _rolar(t, 900);
      await _capturar(t, '05q_jogos_por_time_rolada');
    });
    _tela('11t trocar confronto', (t) async {
      final dados = montarCategoriaSorteada(Categoria.master, demonstracao: false);
      await _abrir(t, '/organizacao/jogos', sessao: _org, organizacao: {'org1'}, dados: dados);
      final alvo = find.text('Trocar um confronto desta rodada');
      await t.scrollUntilVisible(alvo, 200, scrollable: find.byType(Scrollable).first);
      await t.tap(alvo);
      await t.pumpAndSettle();
      final jogo = dados.partidas.firstWhere((p) => p.rodada == 1 && p.turno == 1);
      final nomes = {for (final x in dados.times) x.id: x.nome};
      final novo = dados.times.firstWhere((x) => x.id != jogo.mandanteId && x.id != jogo.visitanteId);
      await t.tap(find.text(nomes[jogo.visitanteId]!).last);
      await t.pumpAndSettle();
      await t.tap(find.text(novo.nome).last);
      await t.pumpAndSettle();
      await _capturar(t, '11t_trocar_confronto');
      await t.tap(find.text('Ver mudanças'));
      await t.pumpAndSettle();
      await _capturar(t, '11u_trocar_confronto_mudancas');
    });
    _tela('08u elenco e ficha do jogador', (t) async {
      await _abrir(t, '/torcedor/tabela');
      await t.tap(find.byType(EscudoClicavel).first);
      await t.pumpAndSettle();
      await t.scrollUntilVisible(find.text('Elenco'), 200, scrollable: find.byType(Scrollable).last);
      await t.pumpAndSettle();
      await _capturar(t, '08u_time_elenco');
      final artilheiro = find.byIcon(Icons.sports_soccer);
      await t.ensureVisible(artilheiro.first);
      await t.pumpAndSettle();
      await t.tap(artilheiro.first);
      await t.pumpAndSettle();
      await _capturar(t, '08v_ficha_do_jogador');
    });
    _tela('03b início com os times', (t) async {
      await _abrir(t, '/torcedor');
      await t.scrollUntilVisible(
        find.text('Times · elencos e estatísticas'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await _rolar(t, 250);
      await _capturar(t, '03b_torcedor_inicio_times');
    });
    _tela('03 início', (t) async {
      await _abrir(t, '/torcedor');
      await _capturar(t, '03_torcedor_inicio');
    });
    _tela('05 jogos', (t) async {
      await _abrir(t, '/torcedor/jogos');
      await _capturar(t, '05_torcedor_jogos');
    });
    _tela('06 detalhe do jogo', (t) async {
      await _abrir(t, '/torcedor/jogos/${comCartoes.id}');
      await _capturar(t, '06_torcedor_jogo_encerrado');
    });
    _tela('07 jogo agendado', (t) async {
      await _abrir(t, '/torcedor/jogos/${agendado.id}');
      await _capturar(t, '07_torcedor_jogo_agendado');
    });
    _tela('08 classificação', (t) async {
      await _abrir(t, '/torcedor/tabela');
      await _capturar(t, '08_torcedor_classificacao');
      await _tocar(t, 'Estatísticas');
      await _capturar(t, '08a_torcedor_artilharia');
      for (final (categoria, arquivo) in const [
        ('Melhor da partida', '08b_torcedor_melhor_da_partida'),
        ('Melhor ataque', '08c_torcedor_melhor_ataque'),
        ('Melhor defesa', '08d_torcedor_melhor_defesa'),
        ('Cartão amarelo', '08e_torcedor_cartao_amarelo'),
        ('Cartão vermelho', '08f_torcedor_cartao_vermelho'),
        ('Todos os cartões', '08g_torcedor_todos_os_cartoes'),
      ]) {
        await _tocar(t, categoria);
        await _capturar(t, arquivo);
      }
    });
    _tela('09c escalação do campeão', (t) async {
      await _abrir(t, '/torcedor/campeoes');
      await _capturar(t, '09b_campeoes');
      await t.tap(find.text('Foggia').first);
      await t.pumpAndSettle();
      await _capturar(t, '09c_escalacao_campeao');
    });
    _tela('09 suspensos', (t) async {
      await _abrir(t, '/torcedor/suspensos');
      await _capturar(t, '09_torcedor_suspensos');
    });
  });

  group('Participante', () {
    _tela('10 login', (t) async {
      await _abrir(t, '/participante');
      await _capturar(t, '10_login');
    });
    _tela('11 vincular ao elenco', (t) async {
      await _abrir(t, '/participante', sessao: _rafael);
      await _capturar(t, '11_participante_vincular');
    });
    _tela('12 aguardando aprovação', (t) async {
      await _abrir(
        t,
        '/participante',
        sessao: _rafael,
        usuarios: {'u1': _usuario(StatusVinculo.pendente)},
      );
      await _capturar(t, '12_participante_aguardando');
    });
    final aprovado = {'u1': _usuario(StatusVinculo.aprovado)};
    _tela('13 início', (t) async {
      await _abrir(t, '/participante', sessao: _rafael, usuarios: aprovado);
      await _capturar(t, '13_participante_inicio');
    });
    _tela('14 meu time', (t) async {
      await _abrir(t, '/participante/time', sessao: _rafael, usuarios: aprovado);
      await _capturar(t, '14_participante_meu_time');
    });
    _tela('14n dirigente muda o número', (t) async {
      final dirigente = {
        'u1': Usuario(
          uid: 'u1',
          email: 'rafael@exemplo.com',
          nome: 'Rafael Souza',
          vinculos: const [
            Vinculo(
              temporadaId: 'master-2027',
              pessoaId: 'rafael-souza',
              timeId: 'SAM',
              papel: Papel.dirigente,
              status: StatusVinculo.aprovado,
            ),
          ],
        ),
      };
      await _abrir(t, '/participante/time', sessao: _rafael, usuarios: dirigente);
      await t.ensureVisible(find.byIcon(Icons.edit_rounded).first);
      await t.pumpAndSettle();
      await _capturar(t, '14n_dirigente_numeros');
      await t.tap(find.byIcon(Icons.edit_rounded).first);
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).last, '10');
      await t.pump();
      await _capturar(t, '14o_dirigente_numero_dialogo');
    });
    _tela('16a avisos do atleta', (t) async {
      await _abrir(t, '/participante/avisos', sessao: _rafael, usuarios: aprovado);
      await _capturar(t, '16a_participante_avisos');
    });
    _tela('16b avisos do técnico', (t) async {
      await _abrir(
        t,
        '/participante/avisos',
        sessao: _rafael,
        usuarios: {
          'u1': const Usuario(
            uid: 'u1',
            email: 'helio@exemplo.com',
            nome: 'Hélio Ramos',
            vinculos: [Vinculo(
              temporadaId: 'master-2027',
              pessoaId: 'helio-ramos',
              timeId: 'SAM',
              papel: Papel.tecnico,
              status: StatusVinculo.aprovado,
            )],
          ),
        },
      );
      await _capturar(t, '16b_participante_avisos_tecnico');
    });
    _tela('16 perfil', (t) async {
      await _abrir(t, '/participante/perfil', sessao: _rafael, usuarios: aprovado);
      await _capturar(t, '16_participante_perfil');
    });
  });

  group('Organização', () {
    Future<MemoriaGestaoRepository> org(
      WidgetTester t,
      String rota, {
      Map<String, Usuario>? usuarios,
    }) => _abrir(
      t,
      rota,
      sessao: _org,
      organizacao: {'org1'},
      dados: _real(),
      usuarios: usuarios,
    );
    final pedido = {'u1': _usuario(StatusVinculo.pendente)};

    _tela('17 conta sem acesso', (t) async {
      await _abrir(t, '/organizacao', sessao: _org);
      await _capturar(t, '17_org_sem_acesso');
    });
    _tela('18 início', (t) async {
      await org(t, '/organizacao', usuarios: pedido);
      await _capturar(t, '18_org_inicio');
    });
    _tela('19 jogos', (t) async {
      await org(t, '/organizacao/jogos');
      await _capturar(t, '19_org_jogos');
    });
    _tela('20 jogo', (t) async {
      await org(t, '/organizacao/jogos/${agendado.id}');
      await _capturar(t, '20_org_jogo_agendado');
    });
    _tela('21 jogo encerrado', (t) async {
      await org(t, '/organizacao/jogos/${encerrado.id}');
      await _capturar(t, '21_org_jogo_encerrado');
    });
    _tela('22 súmula', (t) async {
      await org(t, '/organizacao/jogos/${agendado.id}/sumula');
      await _capturar(t, '22_org_sumula');
      await _rolar(t);
      await _capturar(t, '23_org_sumula_continuacao');
    });
    _tela('24 disciplina', (t) async {
      await org(t, '/organizacao/disciplina');
      await _capturar(t, '24_org_disciplina');
    });
    _tela('25 gestão', (t) async {
      await org(t, '/organizacao/gestao', usuarios: pedido);
      await _capturar(t, '25_org_gestao');
    });
    _tela('26 times', (t) async {
      await org(t, '/organizacao/gestao/times');
      await _capturar(t, '26_org_times');
    });
    _tela('27 editar time', (t) async {
      await org(t, '/organizacao/gestao/times/SAM');
      await _capturar(t, '27_org_editar_time');
    });
    _tela('28 parâmetros', (t) async {
      await org(t, '/organizacao/gestao/parametros');
      await _capturar(t, '28_org_parametros');
      await _rolar(t, 700);
      await _capturar(t, '29_org_parametros_continuacao');
    });
    _tela('29b campeões na gestão', (t) async {
      await org(t, '/organizacao/gestao/campeoes');
      await _capturar(t, '29b_org_campeoes');
      await t.tap(find.text('2023 · Foggia'));
      await t.pumpAndSettle();
      await _capturar(t, '29c_org_editar_campeao');
      await _rolar(t, 700);
      await _capturar(t, '29d_org_editar_campeao_elenco');
    });
    _tela('30 importar elencos', (t) async {
      await org(t, '/organizacao/gestao/elencos');
      await _capturar(t, '30_org_importar_elencos');
    });
    _tela('31 movimentações', (t) async {
      final gestao = await org(t, '/organizacao/gestao/movimentacoes');
      final saiu = gestao.temporada.dados.pessoas.firstWhere((p) => p.id == 'marcos-lima');
      await gestao.registrarMovimentacao(
        'master-2027',
        Movimentacao(
          id: 'mov-1',
          tipo: TipoMovimentacao.lesao,
          pessoaId: saiu.id,
          timeId: saiu.timeId,
          nome: saiu.nome,
          data: DateTime(2027, 2, 27),
          laudo: true,
        ),
      );
      await t.pumpAndSettle();
      await _capturar(t, '31_org_movimentacoes');
    });
    _tela('32 nova movimentação', (t) async {
      await org(t, '/organizacao/gestao/movimentacoes/nova');
      await _tocar(t, 'Troca de goleiro');
      await _tocar(t, 'SAM');
      await _capturar(t, '32_org_nova_movimentacao');
      await _rolar(t);
      await _capturar(t, '33_org_nova_movimentacao_continuacao');
    });
    _tela('34 pedidos de vínculo', (t) async {
      await org(t, '/organizacao/gestao/pedidos', usuarios: pedido);
      await _capturar(t, '34_org_pedidos');
    });
    _tela('35 decisões', (t) async {
      await org(t, '/organizacao/gestao/decisoes');
      await _capturar(t, '35_org_decisoes');
    });
    _tela('36 nova decisão', (t) async {
      await org(t, '/organizacao/gestao/decisoes/nova');
      await _tocar(t, 'COM');
      await _capturar(t, '36_org_nova_decisao');
      await _rolar(t);
      await _capturar(t, '37_org_nova_decisao_continuacao');
    });
    _tela('38 editar decisão', (t) async {
      await org(t, '/organizacao/gestao/decisoes/dec-1');
      await _rolar(t, 500);
      await _capturar(t, '38_org_editar_decisao');
    });
  });

  group('Súmula ao vivo', () {
    Cronometro.animar = false;
    final dados = _real();
    final p = agendado;
    final casa = atletasDoJogo(dados, p, p.mandanteId);
    final fora = atletasDoJogo(dados, p, p.visitanteId);
    LanceAoVivo lance(TipoLance tipo, int i, String time, int tempo, int minuto) => LanceAoVivo(
      tipo: tipo,
      pessoaId: (time == p.mandanteId ? casa : fora)[i].id,
      timeId: time,
      tempo: tempo,
      minuto: minuto,
    );
    SumulaAoVivo emJogo() => SumulaAoVivo.nova(p).copiar(
      etapa: EtapaAoVivo.segundoTempo,
      presentes: {for (final x in [...casa.take(9), ...fora.take(9)]) x.id},
      inicio1: DateTime.now().subtract(const Duration(minutes: 40)),
      fim1: DateTime.now().subtract(const Duration(minutes: 18)),
      inicio2: DateTime.now().subtract(const Duration(minutes: 12, seconds: 37)),
      lances: [
        lance(TipoLance.gol, 0, p.mandanteId, 1, 4),
        lance(TipoLance.amarelo, 1, p.visitanteId, 1, 9),
        lance(TipoLance.gol, 2, p.visitanteId, 1, 15),
        lance(TipoLance.chegada, 9, p.mandanteId, 2, 2),
        lance(TipoLance.gol, 3, p.mandanteId, 2, 11),
      ],
    );
    Future<MemoriaSumulaAoVivoRepository> repo(SumulaAoVivo s) async {
      final r = MemoriaSumulaAoVivoRepository();
      await r.salvar(dados.id, s);
      return r;
    }

    Future<void> org(WidgetTester t, String rota, MemoriaSumulaAoVivoRepository r) => _abrir(
      t,
      rota,
      sessao: _org,
      organizacao: {'org1'},
      dados: dados,
      aoVivo: r,
    );

    _tela('40 presença', (t) async {
      final s = SumulaAoVivo.nova(p).copiar(presentes: {for (final x in casa.take(7)) x.id});
      await org(t, '/organizacao/jogos/${p.id}/ao-vivo', await repo(s));
      await _capturar(t, '40_aovivo_presenca');
    });
    _tela('41 jogo ao vivo', (t) async {
      await org(t, '/organizacao/jogos/${p.id}/ao-vivo', await repo(emJogo()));
      await _capturar(t, '41_aovivo_jogo');
      await _tocar(t, 'Gol');
      await _capturar(t, '42_aovivo_gol');
    });
    _tela('43 fim e árbitro', (t) async {
      final s = emJogo().copiar(etapa: EtapaAoVivo.fim, fim2: DateTime.now());
      await org(t, '/organizacao/jogos/${p.id}/ao-vivo', await repo(s));
      await t.enterText(find.widgetWithText(TextField, 'Nome do árbitro'), 'Rafael Lima');
      await t.enterText(find.widgetWithText(TextField, 'WhatsApp do árbitro (com DDD)'), '(81) 98765-4321');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await _capturar(t, '43_aovivo_fim');
    });
    PedidoAssinatura pedido(SumulaAoVivo s) {
      final textos = TextosSumulaAoVivo(dados, p, s);
      final agora = DateTime.now();
      return PedidoAssinatura(
        codigo: 'K7Q2M9XH4P',
        temporadaId: dados.id,
        partidaId: p.id,
        arbitroNome: 'Rafael Lima',
        telefoneMascarado: '(81) 9••••-4321',
        titulo: textos.titulo,
        descricao: textos.descricao,
        gols: textos.gols,
        cartoes: [...textos.cartoes, ...textos.chegadas],
        criadoEm: agora,
        expiraEm: agora.add(const Duration(hours: 48)),
      );
    }

    _tela('44 árbitro assina', (t) async {
      final s = emJogo().copiar(etapa: EtapaAoVivo.fim);
      final r = MemoriaSumulaAoVivoRepository();
      await r.criarPedido(pedido(s));
      await _abrir(t, '/s/K7Q2M9XH4P', aoVivo: r);
      await t.enterText(find.byType(TextField), 'Jogo sem ocorrências. Boa conduta das equipes.');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await t.tap(find.byType(Checkbox));
      await t.pumpAndSettle();
      await _capturar(t, '44_arbitro_assina');
      await r.assinar('K7Q2M9XH4P', 'Jogo sem ocorrências.');
      await t.pumpAndSettle();
      await _capturar(t, '45_arbitro_assinada');
    });
    _tela('46 mesa vê assinada', (t) async {
      final s = emJogo().copiar(
        etapa: EtapaAoVivo.fim,
        fim2: DateTime.now(),
        arbitro: const ArbitroSumula(nome: 'Rafael Lima', telefone: '81987654321'),
        codigo: 'K7Q2M9XH4P',
      );
      final r = await repo(s);
      await r.criarPedido(pedido(s));
      await r.assinar('K7Q2M9XH4P', 'Jogo sem ocorrências.');
      await org(t, '/organizacao/jogos/${p.id}/ao-vivo', r);
      await _rolar(t, 900);
      await _capturar(t, '46_aovivo_assinada');
    });
    _tela('47 torcedor ao vivo', (t) async {
      final r = await repo(emJogo());
      await _abrir(t, '/torcedor/jogos/${p.id}', dados: dados, aoVivo: r);
      await _capturar(t, '47_torcedor_jogo_aovivo');
      await _abrir(t, '/torcedor/jogos', dados: dados, aoVivo: r);
      await _capturar(t, '48_torcedor_jogos_aovivo');
    });
  });
}

/// Celular que ainda não respondeu sobre notificações.
class _PushPerguntando implements PushRepository {
  @override
  Future<void> sincronizar(Set<String> topicos) async {}
  @override
  Future<bool> precisaPerguntar() async => true;
  @override
  Future<bool> autorizar() async => true;
  @override
  Future<void> recusar() async {}
  @override
  Stream<String> get rotasAbertas => const Stream.empty();
}
