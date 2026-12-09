// Grava o escudo (PNG até 256 px) de cada time cujo arquivo {SIGLA}.png
// está nesta pasta. Sem GRAVAR=true só mostra o plano.
const fs = require('fs');
const path = require('path');
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const temporada = process.env.TEMPORADA || 'master-2027';

(async () => {
  const t = db.collection('temporadas').doc(temporada);
  const times = (await t.collection('times').get()).docs;
  const lote = db.batch();
  for (const f of fs.readdirSync(__dirname).filter((x) => /^[A-Z]{3}\.png$/.test(x))) {
    const sigla = f.slice(0, 3);
    const time = times.find((d) => (d.data().sigla ?? '').toUpperCase() === sigla || d.id.toUpperCase() === sigla);
    if (!time) throw new Error(`time ${sigla} não encontrado`);
    const bytes = fs.readFileSync(path.join(__dirname, f));
    if (bytes.length > 300 * 1024) throw new Error(`${f} passa de 300 KB`);
    lote.update(time.ref, { escudo: bytes });
    console.log(`${sigla} (${time.id} – ${time.data().nome}): escudo ${bytes.length} bytes; antes ${time.data().escudo ? 'tinha' : 'sem'} escudo`);
  }
  if (gravar) await lote.commit();
  console.log(gravar ? 'GRAVADO' : 'Simulação: nada gravado.');
})().catch((e) => { console.error(e); process.exit(1); });
