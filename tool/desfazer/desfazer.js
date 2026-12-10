// Desfaz o teste da súmula ao vivo de 10/12/2026: tira a súmula publicada de
// Udinese x Benevento e apaga a súmula ao vivo e o pedido de assinatura.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const temporada = 'master-2027';

(async () => {
  const t = db.collection('temporadas').doc(temporada);
  const times = Object.fromEntries((await t.collection('times').get()).docs.map((d) => [d.id, d.data().nome]));
  const nome = (id) => times[id] ?? id;
  const encerradas = (await t.collection('partidas').get()).docs.filter((d) => d.data().sumula != null);
  console.log(`Partidas com súmula: ${encerradas.length}`);
  for (const d of encerradas) {
    const p = d.data();
    console.log(`- ${d.id}: ${nome(p.mandanteId)} ${p.sumula.golsMandante} x ${p.sumula.golsVisitante} ${nome(p.visitanteId)} (rodada ${p.rodada})`);
  }
  const alvo = encerradas.filter((d) => {
    const p = d.data();
    return /udinese/i.test(nome(p.mandanteId)) && /benevento/i.test(nome(p.visitanteId))
      && p.sumula.golsMandante === 4 && p.sumula.golsVisitante === 3;
  });
  if (alvo.length !== 1) throw new Error(`esperava 1 jogo Udinese 4 x 3 Benevento, achei ${alvo.length}`);
  const jogo = alvo[0];

  const aoVivo = t.collection('aoVivo').doc(jogo.id);
  const temAoVivo = (await aoVivo.get()).exists;
  const pedidos = (await db.collection('assinaturas').where('partidaId', '==', jogo.id).get()).docs;
  const decisoes = (await t.collection('decisoes').where('partidaOrigemId', '==', jogo.id).get()).docs;
  const pagamentos = (await t.collection('pagamentos').get()).docs;

  console.log(`Jogo: ${jogo.id}`);
  console.log(`  tirar a súmula do jogo`);
  console.log(`  súmula ao vivo: ${temAoVivo ? 'apagar' : 'não existe'}`);
  console.log(`  pedidos de assinatura a apagar: ${pedidos.map((d) => d.id).join(', ') || 'nenhum'}`);
  console.log(`  decisões ligadas ao jogo: ${decisoes.length} (não mexo)`);
  console.log(`  quitações registradas na temporada: ${pagamentos.length} (não mexo)`);

  if (gravar) {
    const lote = db.batch();
    lote.update(jogo.ref, { sumula: null });
    if (temAoVivo) lote.delete(aoVivo);
    for (const d of pedidos) lote.delete(d.ref);
    await lote.commit();
  }
  console.log(gravar ? 'GRAVADO' : 'Simulação: nada gravado.');
})().catch((e) => { console.error(e); process.exit(1); });
