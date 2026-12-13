import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/configuracao_ia.dart';
import '../../domain/repositories/configuracao_ia_repository.dart';

/// `temporadas/{t}/ia/config`: todos leem; só a Organização da categoria
/// grava (regras do Firestore, com limites de tamanho).
class FirestoreConfiguracaoIaRepository implements ConfiguracaoIaRepository {
  final FirebaseFirestore _db;
  FirestoreConfiguracaoIaRepository(this._db);

  DocumentReference<Map<String, dynamic>> _doc(String t) =>
      _db.collection('temporadas').doc(t).collection('ia').doc('config');

  @override
  Stream<ConfiguracaoIa> observar(String temporadaId) => _doc(temporadaId).snapshots().map((s) {
    final d = s.data();
    if (d == null) return const ConfiguracaoIa();
    return ConfiguracaoIa(
      instrucoes: (d['instrucoes'] as String?) ?? '',
      documentos: [
        for (final m in (d['documentos'] as List? ?? const []))
          if (m is Map) DocumentoIa.deMapa(Map<String, Object?>.from(m)),
      ],
      atualizadoEm: (d['atualizadoEm'] as Timestamp?)?.toDate(),
    );
  });

  @override
  Future<void> salvar(String temporadaId, ConfiguracaoIa c) => _doc(temporadaId).set({
    'instrucoes': c.instrucoes,
    'documentos': [for (final d in c.documentos) d.paraMapa()],
    'atualizadoEm': FieldValue.serverTimestamp(),
  });
}
