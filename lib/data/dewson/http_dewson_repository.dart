import 'dart:async';
import 'dart:convert';

import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../domain/repositories/dewson_repository.dart';

/// Endereço público do Worker do Dewson (não é segredo: o app inteiro o usa).
/// Vazio, o botão do Dewson não aparece.
const enderecoDewson = String.fromEnvironment('DEWSON_URL', defaultValue: '');

/// Fala com o Worker do Dewson. Leva só a conversa e o atestado do App Check;
/// nenhuma chave fica no app.
class HttpDewsonRepository implements DewsonRepository {
  final String endereco;
  final http.Client _cliente;
  final Future<String?> Function() _atestado;

  HttpDewsonRepository({
    this.endereco = enderecoDewson,
    http.Client? cliente,
    Future<String?> Function()? atestado,
  }) : _cliente = cliente ?? http.Client(),
       _atestado = atestado ?? (() => FirebaseAppCheck.instance.getToken());

  @override
  bool get disponivel => endereco.isNotEmpty;

  @override
  Future<RespostaDewson> enviar({
    required String categoria,
    required String perfil,
    required List<Map<String, Object?>> conteudos,
  }) async {
    if (!disponivel) return const RespostaErro('O Dewson ainda não está disponível.');
    String? token;
    try {
      token = await _atestado();
    } catch (e) {
      debugPrint('Dewson, App Check: $e');
    }
    if (token == null) {
      return const RespostaErro(
        'Não consegui confirmar que esta é a versão oficial do app. Atualize o app e tente de novo.',
      );
    }
    try {
      final r = await _cliente
          .post(
            Uri.parse('$endereco/v1/conversa'),
            headers: {'content-type': 'application/json', 'x-firebase-appcheck': token},
            body: jsonEncode({'categoria': categoria, 'perfil': perfil, 'conteudos': conteudos}),
          )
          .timeout(const Duration(seconds: 40));
      final json = jsonDecode(utf8.decode(r.bodyBytes));
      if (json is! Map<String, dynamic>) return _falha;
      return switch (json['tipo']) {
        'texto' when json['texto'] is String => RespostaTexto(json['texto'] as String),
        'ferramentas' when json['conteudo'] is Map => _ferramentas(json['conteudo'] as Map<String, dynamic>),
        'erro' when json['mensagem'] is String => RespostaErro(json['mensagem'] as String),
        _ => _falha,
      };
    } on TimeoutException {
      return const RespostaErro('O Dewson demorou demais para responder. Tente de novo.');
    } catch (e) {
      debugPrint('Dewson: $e');
      return const RespostaErro('Sem conexão com o Dewson agora. Confira a internet e tente de novo.');
    }
  }

  static const _falha = RespostaErro('O Dewson não conseguiu responder agora. Tente de novo em instantes.');

  RespostaDewson _ferramentas(Map<String, dynamic> conteudo) {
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
