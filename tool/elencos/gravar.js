// Grava os elencos do Master 2027 (tool/elencos/elencos-master-2027.json).
// Sem GRAVAR=true só mostra o que existe e o que mudaria.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const elencos = require('./elencos-master-2027.json');
const gravar = process.env.GRAVAR === 'true';

(async () => {
  const t = db.collection('temporadas').doc('master-2027');
  const times = (await t.collection('times').get()).docs.map((d) => ({ id: d.id, ...d.data() }));
  console.log('times:', times.map((x) => `${x.id}=${x.sigla ?? ''}`).join(' '));
  const vinc = (await t.collection('vinculos').get()).docs.map((d) => ({ uid: d.id, ...d.data() }));
  console.log('vínculos:', vinc.map((v) => `${v.pessoaId}/${v.papel}/${v.status}`).join(' | ') || 'nenhum');
  const atuais = (await t.collection('pessoas').get()).docs;
  console.log('pessoas hoje:', atuais.map((d) => `${d.id}:${d.data().nome}`).join(' | '));

  for (const [sigla, pessoas] of Object.entries(elencos)) {
    const time = times.find((x) => (x.sigla ?? '').toUpperCase() === sigla || x.id.toUpperCase() === sigla);
    if (!time) throw new Error(`time ${sigla} não encontrado`);
    const novos = new Set(pessoas.map((p) => p.id));
    const lote = db.batch();
    const saem = atuais.filter((d) => d.data().timeId === time.id && !novos.has(d.id));
    for (const d of saem) lote.delete(d.ref);
    for (const p of pessoas) {
      lote.set(t.collection('pessoas').doc(p.id), {
        nome: p.nome, timeId: time.id, funcao: 'atleta', numero: p.numero,
        goleiro: p.goleiro, dirigente: p.dirigente, saiuEm: null,
      });
    }
    console.log(`${sigla} (${time.id}): ${pessoas.length} pessoas, removidas ${saem.map((d) => d.id).join(',') || '-'}`);
    if (gravar) await lote.commit();
  }
  console.log(gravar ? 'GRAVADO' : 'Simulação: nada gravado.');
})().catch((e) => { console.error(e); process.exit(1); });
