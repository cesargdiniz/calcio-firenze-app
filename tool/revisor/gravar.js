// Temporário: cria o atleta "Revisão Google" no Foggia do Super Master 2027 e
// vincula (aprovado) a conta de teste usada pela revisão do Google Play.
// Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';
const EMAIL = 'revisao.calcio@gmail.com';
const T = 'super-master-2027';
const PESSOA = 'fog-revisao';

(async () => {
  let u;
  try {
    u = await admin.auth().getUserByEmail(EMAIL);
  } catch (e) {
    console.log(`A conta ${EMAIL} ainda não existe no login (${e.code}).`);
    process.exit(1);
  }
  console.log(`Conta encontrada: uid ${u.uid}, provedores ${u.providerData.map((p) => p.providerId).join(',')}`);
  const t = db.collection('temporadas').doc(T);
  const time = await t.collection('times').doc('FOG').get();
  console.log('Time FOG existe:', time.exists, time.exists ? time.data().nome : '');
  if (!time.exists) process.exit(1);
  const usuario = await db.collection('usuarios').doc(u.uid).get();
  console.log('Cadastro do usuário existe:', usuario.exists);
  for (const c of ['master-2027', 'livre-2027', T]) {
    const v = await db.collection('temporadas').doc(c).collection('vinculos').doc(u.uid).get();
    console.log(`Vínculo em ${c}:`, v.exists ? JSON.stringify(v.data()) : 'nenhum');
  }
  const nome = 'Revisão Google';
  console.log('Plano: apagar os vínculos dessa conta no Master e no Livre.');
  console.log(`Plano: pessoa ${PESSOA} "${nome}" no FOG (nº 99) e vínculo aprovado de atleta.`);
  if (!gravar) return console.log('Simulação: nada gravado.');
  const lote = db.batch();
  // Pedidos de teste feitos com essa conta no Master e no Livre (recusado e
  // pendente, ligados a atletas reais): apagar.
  for (const c of ['master-2027', 'livre-2027']) {
    lote.delete(db.collection('temporadas').doc(c).collection('vinculos').doc(u.uid));
  }
  lote.set(t.collection('pessoas').doc(PESSOA), {
    nome, timeId: 'FOG', funcao: 'atleta', numero: 99, goleiro: false, posicao: null, dirigente: false, saiuEm: null,
  });
  lote.set(db.collection('usuarios').doc(u.uid), {
    nome, email: EMAIL, perfil: 'participante', atualizadoEm: admin.firestore.FieldValue.serverTimestamp(),
  }, { merge: true });
  lote.set(t.collection('vinculos').doc(u.uid), {
    nome, email: EMAIL, pessoaId: PESSOA, timeId: 'FOG', papel: 'atleta', status: 'aprovado',
    atualizadoEm: admin.firestore.FieldValue.serverTimestamp(), decididoEm: admin.firestore.FieldValue.serverTimestamp(),
  });
  await lote.commit();
  console.log('GRAVADO');
})().catch((e) => { console.error(e); process.exit(1); });
