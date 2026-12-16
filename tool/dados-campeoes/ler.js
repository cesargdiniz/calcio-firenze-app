// Temporário, só leitura: primeiras partidas de cada categoria em 2027.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
(async () => {
  for (const t of ['master-2027', 'livre-2027', 'super-master-2027']) {
    const s = await db.collection('temporadas').doc(t).collection('partidas').orderBy('inicio').limit(6).get();
    const aj = await db.collection('temporadas').doc(t).collection('calendario').doc('ajustes').get();
    console.log(`== ${t}: ${s.size} primeiras`);
    for (const d of s.docs) {
      const p = d.data();
      const dt = p.inicio.toDate().toLocaleString('pt-BR', { timeZone: 'America/Belem' });
      console.log(`${dt} ${p.mandanteId || p.mandante || ''} x ${p.visitanteId || p.visitante || ''} (${p.fase || p.rodada || ''})`);
    }
    console.log('ajustes de horário:', aj.exists ? Object.keys(aj.data().horarios || {}).length : 0);
  }
})().catch((e) => { console.error(e); process.exit(1); });
