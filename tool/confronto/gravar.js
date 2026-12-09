// Grava mandante e visitante dos jogos do plano (tool/confronto_abertura.dart).
const fs = require('fs');
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
(async () => {
  const plano = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const col = db.collection('temporadas').doc('master-2027').collection('partidas');
  const lote = db.batch();
  for (const p of plano) lote.update(col.doc(p.id), { mandanteId: p.mandanteId, visitanteId: p.visitanteId });
  await lote.commit();
  console.log(`GRAVADO: ${plano.length} jogos`);
})().catch((e) => { console.error(e); process.exit(1); });
