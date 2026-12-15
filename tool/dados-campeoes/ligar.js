// Temporário: liga os campeões do Master (lista gravada) aos atletas de hoje.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const LIGACOES = [
 {
  "ano": 2026,
  "nome": "Wendell",
  "pessoaId": "udi-dirigente",
  "atual": "Wendell Aviz (Udinese)"
 },
 {
  "ano": 2026,
  "nome": "José neto",
  "pessoaId": "udi-43",
  "atual": "Zé Neto (Udinese)"
 },
 {
  "ano": 2026,
  "nome": "Jadilson",
  "pessoaId": "udi-25",
  "atual": "Jadilson (Jajá) (Udinese)"
 },
 {
  "ano": 2025,
  "nome": "Berg",
  "pessoaId": "fog-40",
  "atual": "Berg Ramos (Foggia)"
 },
 {
  "ano": 2025,
  "nome": "Enéas",
  "pessoaId": "udi-24",
  "atual": "Enéas (Bebeto) (Udinese)"
 },
 {
  "ano": 2023,
  "nome": "Cesar",
  "pessoaId": "fog-80",
  "atual": "Cesar Diniz (Foggia)"
 },
 {
  "ano": 2022,
  "nome": "Cesar",
  "pessoaId": "fog-80",
  "atual": "Cesar Diniz (Foggia)"
 },
 {
  "ano": 2021,
  "nome": "Tárik Toda",
  "pessoaId": "sam-16",
  "atual": "Tarik (Sampdoria)"
 }
];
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
