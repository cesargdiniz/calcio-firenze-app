import 'dart:async';
import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/repositories/trevia_repository.dart';

/// Endereço público do Worker da Trev.ia (não é segredo: o app inteiro o usa).
/// Vazio, o botão da Trev.ia não aparece.
const enderecoTrevia = String.fromEnvironment(
  'TREVIA_URL',
  defaultValue: 'https://calcio-trevia.cesargdiniz.workers.dev',
);

/// Fala com o Worker da Trev.ia. Leva só a conversa e o atestado do App Check;
/// nenhuma chave fica no app.
class HttpTreviaRepository implements TreviaRepository {
  final String endereco;
  final http.Client _cliente;
  final Future<String?> Function() _atestado;

  HttpTreviaRepository({
    this.endereco = enderecoTrevia,
    http.Client? cliente,
    Future<String?> Function()? atestado,
  }) : _cliente = cliente ?? http.Client(),
       _atestado = atestado ?? (() => FirebaseAppCheck.instance.getToken());

  @override
  bool get disponivel => endereco.isNotEmpty;

  @override
  Future<void> aquecer() async {
    if (!disponivel) return;
    try {
      await _cliente.get(Uri.parse('$endereco/aquecer')).timeout(const Duration(seconds: 10));
    } catch (_) {
      // Só preparação: se falhar, a pergunta segue normalmente.
    }
  }

  @override
  Future<RespostaTrevia> enviar({
    required String temporada,
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
    QuemPergunta? quem,
    String? resumo,
    void Function(String textoAteAgora)? aoParcial,
  }) async {
    if (!disponivel) return const RespostaErro('A Trev.ia ainda não está disponível.');
    String? token;
    try {
      token = await _atestado();
    } catch (e) {
      debugPrint('Trevia, App Check: $e');
    }
    if (token == null) {
      return const RespostaErro(
        'Não consegui confirmar que esta é a versão oficial do app. Atualize o app e tente de novo.',
      );
    }
    try {
      final pedido = http.Request('POST', Uri.parse('$endereco/v1/conversa'))
        ..headers.addAll({'content-type': 'application/json', 'x-firebase-appcheck': token})
        ..body = jsonEncode({
          'temporada': temporada,
          'categoria': categoria,
          'perfil': perfil,
          if (aoParcial != null) 'fluxo': true,
          if (quem != null && quem.toJson().isNotEmpty) 'quem': quem.toJson(),
          if (resumo != null && resumo.isNotEmpty) 'resumo': resumo,
          'conteudos': conteudos,
        });
      final r = await _cliente.send(pedido).timeout(_espera);
      final linhas = r.stream.transform(utf8.decoder).transform(const LineSplitter()).timeout(_espera);
      if (!(r.headers['content-type'] ?? '').contains('ndjson')) {
        final resposta = _interpretar(jsonDecode(await linhas.join('\n')));
        if (resposta is RespostaErro && r.statusCode == 503 && !resposta.repetir) {
          return RespostaErro(resposta.mensagem, repetir: true);
        }
        return resposta;
      }
      // Fluxo: pedaços { tipo: parcial } e, no fim, a resposta inteira.
      var ateAgora = '';
      RespostaTrevia? fim;
      await for (final linha in linhas) {
        if (linha.trim().isEmpty) continue;
        final j = jsonDecode(linha);
        if (j is Map && j['tipo'] == 'parcial' && j['texto'] is String) {
          ateAgora += j['texto'] as String;
          aoParcial?.call(ateAgora);
        } else {
          fim = _interpretar(j);
        }
      }
      return fim ?? _falha;
    } on TimeoutException {
      return const RespostaErro('A Trev.ia demorou demais para responder. Tente de novo.', repetir: true);
    } catch (e) {
      debugPrint('Trevia: $e');
      return const RespostaErro('Sem conexão com a Trev.ia agora. Confira a internet e tente de novo.', repetir: true);
    }
  }

  /// Tempo máximo sem receber nada do servidor.
  static const _espera = Duration(seconds: 40);

  RespostaTrevia _interpretar(Object? json) {
    if (json is! Map<String, dynamic>) return _falha;
    return switch (json['tipo']) {
      'texto' when json['texto'] is String => RespostaTexto(json['texto'] as String),
      'ferramentas' when json['conteudo'] is Map => _ferramentas(json['conteudo'] as Map<String, dynamic>),
      'erro' when json['mensagem'] is String => RespostaErro(json['mensagem'] as String, repetir: json['repetir'] == true),
      _ => _falha,
    };
  }

  static const _falha = RespostaErro('A Trev.ia não conseguiu responder agora. Tente de novo em instantes.', repetir: true);

  RespostaTrevia _ferramentas(Map<String, dynamic> conteudo) {
    final partes = conteudo['parts'];
    if (partes is! List) return _falha;
    final chamadas = [
      for (final p in partes)
        if (p is Map && p['functionCall'] is Map)
          ChamadaFerramenta(
            '${(p['functionCall'] as Map)['name']}',
            Map<String, Object?>.from(((p['functionCall'] as Map)['args'] as Map?) ?? const {}),
          ),
    ];
    if (chamadas.isEmpty) return _falha;
    return RespostaFerramentas(chamadas, conteudo);
  }
}
