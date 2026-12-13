import 'dart:typed_data';

import 'package:calcio_firenze/app/app.dart';
import 'package:calcio_firenze/data/exemplo/temporada_exemplo.dart';
import 'package:calcio_firenze/data/memoria/memoria_repositories.dart';
import 'package:calcio_firenze/data/memoria/memoria_sumula_ao_vivo_repository.dart';
import 'package:calcio_firenze/domain/entities/categoria.dart';
import 'package:calcio_firenze/domain/entities/temporada.dart';
import 'package:calcio_firenze/domain/entities/usuario.dart';
import 'package:calcio_firenze/domain/usecases/montar_painel.dart';
import 'package:calcio_firenze/domain/usecases/montar_situacao.dart';
import 'package:calcio_firenze/shared/compartilhar/saida_imagem.dart';
import 'package:calcio_firenze/shared/pdf/saida_pdf.dart';
import 'package:calcio_firenze/shared/seletor_imagem.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:calcio_firenze/domain/repositories/configuracao_ia_repository.dart';
import 'package:calcio_firenze/domain/repositories/trevia_repository.dart';

/// Monta o app com dados de exemplo e repositórios em memória, em tela de
/// celular. A [categoria] simula a escolha já feita (nula: primeira
/// abertura). Devolve a gestão para os testes inspecionarem o que foi gravado.
Future<MemoriaGestaoRepository> abrirApp(
  WidgetTester tester, {
  String inicio = '/',
  Sessao? sessao,
  Map<String, Usuario>? usuarios,
  Set<String> organizacao = const {},
  DadosTemporada? dados,
  SaidaPdf? saidaPdf,
  SaidaImagem? saidaImagem,
  SeletorImagem? seletorImagem,
  String? categoria = 'master-2027',
  String? perfilSalvo,
  Map<String, List<Categoria>>? organizacaoPorCategoria,
  Map<String, String>? emailsDasContas,
  List<DadosTemporada> outrasTemporadas = const [],
  MemoriaSumulaAoVivoRepository? aoVivo,
  TreviaRepository? trevia,
  ConfiguracaoIaRepository? configuracaoIa,
  Size tela = const Size(414, 896),
  double densidade = 3,
}) async {
  tester.view.physicalSize = tela * densidade;
  tester.view.devicePixelRatio = densidade;
  addTearDown(tester.view.reset);

  final repoUsuarios = MemoriaUsuarioRepository(usuarios);
  final temporada = MemoriaTemporadaRepository(
    dados ?? montarTemporadaExemplo(),
    outrasTemporadas,
  );
  final gestao = MemoriaGestaoRepository(repoUsuarios, temporada);

  DateTime agora() => TemporadaExemploRepository.agora;
  await tester.pumpWidget(
    CalcioApp(
      temporada: temporada,
      auth: MemoriaAuthRepository(sessao: sessao),
      usuarios: repoUsuarios,
      organizacao: MemoriaOrganizacaoRepository(organizacao, organizacaoPorCategoria, emailsDasContas),
      gestao: gestao,
      montarPainel: MontarPainel(agora: agora),
      montarSituacao: MontarSituacao(agora: agora),
      preferencias: MemoriaPreferencias(categoria, perfilSalvo),
      saidaPdf: saidaPdf ?? const SaidaPdfDoAparelho(),
      saidaImagem: saidaImagem ?? const SaidaImagemDoAparelho(),
      seletorImagem: seletorImagem ?? const SeletorImagemDoAparelho(),
      aoVivo: aoVivo,
      trevia: trevia,
      configuracaoIa: configuracaoIa,
      initialLocation: inicio,
    ),
  );
  // A abertura segue sozinha para a escolha do perfil ao fim da animação.
  await tester.pumpAndSettle();
  return gestao;
}

/// Rola até o botão com [texto] e aciona direto (evita toques que caem
/// atrás da barra de abas em telas longas).
Future<void> acionar(WidgetTester tester, String texto) async {
  final alvo = find.text(texto);
  await tester.scrollUntilVisible(alvo, 200, scrollable: find.byType(Scrollable).first);
  final botao = find.ancestor(
    of: alvo,
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  );
  (tester.widget(botao.first) as ButtonStyleButton).onPressed!();
  await tester.pumpAndSettle();
}

/// Guarda as imagens compartilhadas em vez de abrir o compartilhamento.
class ImagensCompartilhadas implements SaidaImagem {
  final enviadas = <(String nome, String legenda, int bytes)>[];

  @override
  Future<void> compartilhar(
    Uint8List png, {
    required String nomeArquivo,
    required String legenda,
  }) async => enviadas.add((nomeArquivo, legenda, png.length));
}
