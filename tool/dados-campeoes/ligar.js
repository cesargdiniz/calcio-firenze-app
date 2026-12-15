// Temporário: liga os campeões do Master (lista gravada) aos atletas de hoje.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const LIGACOES = [{"ano": 2023, "nome": "Clayton", "pessoaId": "fog-10", "atual": "Cleiton Madetintas (Foggia)"}, {"ano": 2022, "nome": "Clayton", "pessoaId": "fog-10", "atual": "Cleiton Madetintas (Foggia)"}];
(async () => {
  const ref = db.collection('temporadas').doc('master-2027').collection('campeoes').doc('lista');
  const doc = await ref.get();
  const titulos = doc.data().titulos;
  let n = 0;
  for (const l of LIGACOES) {
    const t = titulos.find((x) => x.ano === l.ano);
    const j = t && t.elenco.find((e) => e.nome === l.nome);
    if (!j) { console.log('NÃO ACHEI', l.ano, l.nome); continue; }
    j.atleta = { categoria: 'master', pessoaId: l.pessoaId };
    n++;
    console.log(`${l.ano} ${t.campeao}: ${l.nome} -> ${l.atual}`);
  }
  console.log(`Ligações: ${n} de ${LIGACOES.length}`);
  if (!gravar) return console.log('Simulação: nada gravado.');
  await ref.update({ titulos, atualizadoEm: admin.firestore.FieldValue.serverTimestamp() });
  console.log('GRAVADO');
})().catch((e) => { console.error(e); process.exit(1); });
