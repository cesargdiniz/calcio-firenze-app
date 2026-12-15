// Temporário: liga os campeões do Master (lista gravada) aos atletas de hoje.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const LIGACOES = [
 {
  "ano": 2026,
  "nome": "França",
  "pessoaId": "udi-1",
  "atual": "França (Udinese)"
 },
 {
  "ano": 2026,
  "nome": "Willian",
  "pessoaId": "udi-12",
  "atual": "Willian (Udinese)"
 },
 {
  "ano": 2026,
  "nome": "Darlan",
  "pessoaId": "udi-61",
  "atual": "Darlan (Udinese)"
 },
 {
  "ano": 2026,
  "nome": "Marcos Vinícius",
  "pessoaId": "mil-26",
  "atual": "Marcos Vinícius (Milan)"
 },
 {
  "ano": 2026,
  "nome": "Alex Souza",
  "pessoaId": "com-30",
  "atual": "Alex Souza (Como 1907)"
 },
 {
  "ano": 2026,
  "nome": "Enrique",
  "pessoaId": "fog-11",
  "atual": "Enrique (Foggia)"
 },
 {
  "ano": 2026,
  "nome": "Fábio Moraes",
  "pessoaId": "fog-34",
  "atual": "Fábio Moraes (Foggia)"
 },
 {
  "ano": 2026,
  "nome": "Macapá",
  "pessoaId": "ben-35",
  "atual": "Macapá (Benevento)"
 },
 {
  "ano": 2025,
  "nome": "Marcelo Farias",
  "pessoaId": "sas-63",
  "atual": "Marcelo Farias (Sassuolo)"
 },
 {
  "ano": 2025,
  "nome": "Rudd Anaisse",
  "pessoaId": "int-11",
  "atual": "Rudd Anaisse (Inter)"
 },
 {
  "ano": 2025,
  "nome": "Carneiro",
  "pessoaId": "int-dirigente",
  "atual": "Carneiro (Inter)"
 },
 {
  "ano": 2025,
  "nome": "Paulo Anaisse",
  "pessoaId": "com-46",
  "atual": "Paulo Anaisse (Como 1907)"
 },
 {
  "ano": 2025,
  "nome": "Marcelo Anaisse",
  "pessoaId": "int-80",
  "atual": "Marcelo Anaisse (Inter)"
 },
 {
  "ano": 2025,
  "nome": "Haroldo Carneiro",
  "pessoaId": "int-97",
  "atual": "Haroldo Carneiro (Inter)"
 },
 {
  "ano": 2024,
  "nome": "Ferreira",
  "pessoaId": "sas-dirigente",
  "atual": "Ferreira (Sassuolo)"
 },
 {
  "ano": 2024,
  "nome": "Jamerson",
  "pessoaId": "int-55",
  "atual": "Jamerson (Inter)"
 },
 {
  "ano": 2024,
  "nome": "Paulinho Macaco",
  "pessoaId": "com-85",
  "atual": "Paulinho Macaco (Como 1907)"
 },
 {
  "ano": 2024,
  "nome": "Hélio",
  "pessoaId": "fio-45",
  "atual": "Hélio (Fiorentina)"
 },
 {
  "ano": 2023,
  "nome": "Netão",
  "pessoaId": "fog-dirigente",
  "atual": "Netão (Foggia)"
 },
 {
  "ano": 2023,
  "nome": "Rafael Melul",
  "pessoaId": "fio-76",
  "atual": "Rafael Melul (Fiorentina)"
 },
 {
  "ano": 2023,
  "nome": "Klelio",
  "pessoaId": "mil-50",
  "atual": "Klelio (Sassuolo)"
 },
 {
  "ano": 2023,
  "nome": "Dudu",
  "pessoaId": "juv-38",
  "atual": "Dudu (Juventus)"
 },
 {
  "ano": 2023,
  "nome": "Cleuby",
  "pessoaId": "fio-18",
  "atual": "Cleuby (Fiorentina)"
 },
 {
  "ano": 2022,
  "nome": "Olavo",
  "pessoaId": "fog-83",
  "atual": "Olavo (Foggia)"
 },
 {
  "ano": 2022,
  "nome": "Paulo Paiva",
  "pessoaId": "sam-40",
  "atual": "Paulo Paiva (Sampdoria)"
 },
 {
  "ano": 2022,
  "nome": "Silas",
  "pessoaId": "ben-55",
  "atual": "Silas (Benevento)"
 },
 {
  "ano": 2022,
  "nome": "Claudio Barbalho",
  "pessoaId": "com-45",
  "atual": "Cláudio Barbalho (Como 1907)"
 },
 {
  "ano": 2022,
  "nome": "Macapá",
  "pessoaId": "ben-35",
  "atual": "Macapá (Benevento)"
 },
 {
  "ano": 2021,
  "nome": "Antonio Marcos",
  "pessoaId": "ben-13",
  "atual": "Antonio Marcos (Benevento)"
 },
 {
  "ano": 2021,
  "nome": "Jhovan",
  "pessoaId": "fio-dirigente",
  "atual": "Jhovan (Fiorentina)"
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
