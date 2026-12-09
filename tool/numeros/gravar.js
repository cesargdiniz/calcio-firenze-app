// Grava os números finais das camisas (tool/numeros/numeros.json, por sigla).
// Cada time listado precisa ter todos os atletas ativos, sem número repetido.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const numeros = require('./numeros.json');
const gravar = process.env.GRAVAR === 'true';
const norm = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase().trim();

(async () => {
  const t = db.collection('temporadas').doc('master-2027');
  const times = (await t.collection('times').get()).docs.map((d) => ({ id: d.id, ...d.data() }));
  const pessoas = (await t.collection('pessoas').get()).docs.map((d) => ({ id: d.id, ref: d.ref, ...d.data() }));
  const lote = db.batch();
  for (const [sigla, mapa] of Object.entries(numeros)) {
    const time = times.find((x) => (x.sigla ?? '').toUpperCase() === sigla || x.id.toUpperCase() === sigla);
    if (!time) throw new Error(`time ${sigla} não encontrado`);
    const elenco = pessoas.filter((p) => p.timeId === time.id && !p.saiuEm);
    const usados = Object.values(mapa);
    if (new Set(usados).size !== usados.length) throw new Error(`${sigla}: número repetido`);
    const faltam = elenco.filter((p) => !Object.keys(mapa).some((n) => norm(n) === norm(p.nome)));
    if (faltam.length) throw new Error(`${sigla}: sem número para ${faltam.map((p) => p.nome).join(', ')}`);
    for (const [nome, num] of Object.entries(mapa)) {
      const p = elenco.find((x) => norm(x.nome) === norm(nome));
      if (!p) throw new Error(`${sigla}: "${nome}" não está no elenco`);
      if (!Number.isInteger(num) || num < 1 || num > 99) throw new Error(`${sigla}: número inválido para ${nome}`);
      lote.update(p.ref, { numero: num });
      console.log(`${sigla} ${p.nome} (${p.id}): ${p.numero} → ${num}`);
    }
  }
  if (gravar) await lote.commit();
  console.log(gravar ? 'GRAVADO' : 'Simulação: nada gravado.');
})().catch((e) => { console.error(e); process.exit(1); });
