// Temporário, só leitura: campeões gravados e elencos atuais de 2027.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
(async () => {
  const saida = {};
  for (const t of ['master-2027', 'livre-2027', 'super-master-2027']) {
    const ref = db.collection('temporadas').doc(t);
    const camp = await ref.collection('campeoes').doc('lista').get();
    const times = await ref.collection('times').get();
    const pessoas = await ref.collection('pessoas').get();
    saida[t] = {
      campeoes: camp.exists ? camp.data().titulos : null,
      times: Object.fromEntries(times.docs.map((d) => [d.id, d.data().nome])),
      pessoas: pessoas.docs.map((d) => {
        const p = d.data();
        return { id: d.id, nome: p.nome, timeId: p.timeId, funcao: p.funcao, saiu: p.saiuEm ? true : false };
      }),
    };
  }
  console.log('DADOS_INICIO');
  console.log(Buffer.from(JSON.stringify(saida)).toString('base64'));
  console.log('DADOS_FIM');
})().catch((e) => { console.error(e); process.exit(1); });
