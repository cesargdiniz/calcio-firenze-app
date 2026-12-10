import 'package:calcio_regras/calcio_regras.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/sumula_ao_vivo.dart';
import '../../domain/repositories/sumula_ao_vivo_repository.dart';

/// `temporadas/{t}/aoVivo/{partidaId}` (todos leem; a Organização grava) e
/// `assinaturas/{codigo}` (quem tem o link lê e assina uma vez).
class FirestoreSumulaAoVivoRepository implements SumulaAoVivoRepository {
  final FirebaseFirestore _db;

  FirestoreSumulaAoVivoRepository(this._db);

  CollectionReference<Map<String, dynamic>> _aoVivo(String t) =>
      _db.collection('temporadas').doc(t).collection('aoVivo');

  DocumentReference<Map<String, dynamic>> _pedido(String codigo) =>
      _db.collection('assinaturas').doc(codigo);

  @override
  Stream<SumulaAoVivo?> observar(String temporadaId, String partidaId) => _aoVivo(temporadaId)
      .doc(partidaId)
      .snapshots()
      .map((s) => s.exists ? sumulaAoVivoDeMapa(s.id, s.data()!) : null);

  @override
  Stream<List<SumulaAoVivo>> observarEmAndamento(String temporadaId) => _aoVivo(temporadaId)
      .where('publicada', isEqualTo: false)
      .snapshots()
      .map((s) => [for (final d in s.docs) sumulaAoVivoDeMapa(d.id, d.data())]);

  @override
  Future<void> salvar(String temporadaId, SumulaAoVivo sumula) =>
      _aoVivo(temporadaId).doc(sumula.partidaId).set(sumulaAoVivoParaMapa(sumula));

  @override
  Future<void> excluir(String temporadaId, String partidaId) =>
      _aoVivo(temporadaId).doc(partidaId).delete();

  @override
  Future<void> criarPedido(PedidoAssinatura p) => _pedido(p.codigo).set({
    'temporadaId': p.temporadaId,
    'partidaId': p.partidaId,
    'arbitroNome': p.arbitroNome,
    'telefone': p.telefoneMascarado,
    'titulo': p.titulo,
    'descricao': p.descricao,
    'gols': p.gols,
    'cartoes': p.cartoes,
    'criadoEm': Timestamp.fromDate(p.criadoEm),
    'expiraEm': Timestamp.fromDate(p.expiraEm),
    'assinadaEm': null,
    'observacoes': '',
  });

  @override
  Future<void> excluirPedido(String codigo) => _pedido(codigo).delete();

  @override
  Stream<PedidoAssinatura?> observarPedido(String codigo) =>
      _pedido(codigo).snapshots().map((s) => s.exists ? pedidoDeMapa(s.id, s.data()!) : null);

  @override
  Future<void> assinar(String codigo, String observacoes) => _pedido(codigo).update({
    'assinadaEm': FieldValue.serverTimestamp(),
    'observacoes': observacoes,
  });
}

DateTime? _data(Object? v) => (v as Timestamp?)?.toDate();
Timestamp? _ts(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

Map<String, dynamic> sumulaAoVivoParaMapa(SumulaAoVivo s) => {
  'mandanteId': s.mandanteId,
  'visitanteId': s.visitanteId,
  'etapa': s.etapa.name,
  'presentes': s.presentes.toList()..sort(),
  'lances': [
    for (final l in s.lances)
      {
        'tipo': l.tipo.name,
        'pessoaId': l.pessoaId,
        'timeId': l.timeId,
        'tempo': l.tempo,
        'minuto': l.minuto,
      },
  ],
  'inicio1': _ts(s.inicio1),
  'fim1': _ts(s.fim1),
  'inicio2': _ts(s.inicio2),
  'fim2': _ts(s.fim2),
  'melhor': s.melhor == null
      ? null
      : {'pessoaId': s.melhor!.pessoaId, 'timeId': s.melhor!.timeId},
  'arbitro': s.arbitro == null ? null : {'nome': s.arbitro!.nome, 'telefone': s.arbitro!.telefone},
  'codigo': s.codigo,
  'observacoes': s.observacoes,
  'assinatura': s.assinatura == null
      ? null
      : {
          'nome': s.assinatura!.nome,
          'telefone': s.assinatura!.telefoneMascarado,
          'assinadaEm': Timestamp.fromDate(s.assinatura!.assinadaEm),
          'codigo': s.assinatura!.codigo,
        },
  'publicada': s.publicada,
};

SumulaAoVivo sumulaAoVivoDeMapa(String id, Map<String, dynamic> m) => SumulaAoVivo(
  partidaId: id,
  mandanteId: m['mandanteId'] as String? ?? '',
  visitanteId: m['visitanteId'] as String? ?? '',
  etapa: EtapaAoVivo.values.where((e) => e.name == m['etapa']).firstOrNull ?? EtapaAoVivo.presenca,
  presentes: {for (final x in (m['presentes'] as List? ?? const [])) x as String},
  lances: [
    for (final x in (m['lances'] as List? ?? const []))
      if (x case final Map<Object?, Object?> l)
        LanceAoVivo(
          tipo: TipoLance.values.where((e) => e.name == l['tipo']).firstOrNull ?? TipoLance.gol,
          pessoaId: l['pessoaId'] as String? ?? '',
          timeId: l['timeId'] as String? ?? '',
          tempo: (l['tempo'] as num?)?.toInt() ?? 1,
          minuto: (l['minuto'] as num?)?.toInt() ?? 0,
        ),
  ],
  inicio1: _data(m['inicio1']),
  fim1: _data(m['fim1']),
  inicio2: _data(m['inicio2']),
  fim2: _data(m['fim2']),
  melhor: switch (m['melhor']) {
    {'pessoaId': final String pessoa, 'timeId': final String time} => MelhorDaPartida(
      pessoaId: pessoa,
      timeId: time,
    ),
    _ => null,
  },
  arbitro: switch (m['arbitro']) {
    {'nome': final String nome, 'telefone': final String tel} => ArbitroSumula(
      nome: nome,
      telefone: tel,
    ),
    _ => null,
  },
  codigo: m['codigo'] as String?,
  observacoes: m['observacoes'] as String?,
  assinatura: switch (m['assinatura']) {
    {
      'nome': final String nome,
      'telefone': final String tel,
      'assinadaEm': final Timestamp em,
      'codigo': final String codigo,
    } =>
      AssinaturaSumula(nome: nome, telefoneMascarado: tel, assinadaEm: em.toDate(), codigo: codigo),
    _ => null,
  },
  publicada: m['publicada'] == true,
);

PedidoAssinatura pedidoDeMapa(String codigo, Map<String, dynamic> m) => PedidoAssinatura(
  codigo: codigo,
  temporadaId: m['temporadaId'] as String? ?? '',
  partidaId: m['partidaId'] as String? ?? '',
  arbitroNome: m['arbitroNome'] as String? ?? '',
  telefoneMascarado: m['telefone'] as String? ?? '',
  titulo: m['titulo'] as String? ?? '',
  descricao: m['descricao'] as String? ?? '',
  gols: [for (final x in (m['gols'] as List? ?? const [])) '$x'],
  cartoes: [for (final x in (m['cartoes'] as List? ?? const [])) '$x'],
  criadoEm: _data(m['criadoEm']) ?? DateTime.now(),
  expiraEm: _data(m['expiraEm']) ?? DateTime.now(),
  assinadaEm: _data(m['assinadaEm']),
  observacoes: m['observacoes'] as String?,
);
