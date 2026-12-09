// Registra no histórico as trocas entre times do Master 2027.
// As 3 primeiras já estão nos elencos (só o registro); a de Sassuolo x Milan
// também move os atletas. Sem GRAVAR=true só mostra o plano.
const admin = require('firebase-admin');
admin.initializeApp({ projectId: 'calcio-firenze' });
const db = admin.firestore();
const gravar = process.env.GRAVAR === 'true';

// [nome A, sigla do time de A antes, nome B, sigla do time de B antes, já aplicada nos elencos?]
const TROCAS = [
  ['Afonso Nascimento', 'MIL', 'Teen', 'SAM', true],
  ['Haroldo Carneiro', 'BEN', 'Edilson', 'INT', true],
  ['Ricardo Lameira', 'UDI', 'Jadilson (Jajá)', 'FIO', true],
  ['Herik Menineia', 'SAS', 'Klelio', 'MIL', false],
  ['Walasi', 'SAS', 'Pedro Silva', 'MIL', false],
];

const norm = (s) => s.normalize('NFD').replace(/[̀-ͯ]/g, '').toLowerCase();

(async () => {
  const t = db.collection('temporadas').doc('master-2027');
  const times = (await t.collection('times').get()).docs.map((d) => ({ id: d.id, ...d.data() }));
  const timeDe = (sigla) => {
    const x = times.find((y) => (y.sigla ?? '').toUpperCase() === sigla || y.id.toUpperCase() === sigla);
    if (!x) throw new Error(`time ${sigla} não encontrado`);
    return x.id;
  };
  const pessoas = new Map((await t.collection('pessoas').get()).docs.map((d) => [d.id, { id: d.id, ...d.data() }]));
  const movs = (await t.collection('movimentacoes').get()).docs.map((d) => d.data());
  const achar = (nome) => {
    const r = [...pessoas.values()].filter((p) => norm(p.nome) === norm(nome) && !p.saiuEm);
    if (r.length !== 1) throw new Error(`"${nome}": ${r.length} encontrados`);
    return r[0];
  };
  const livre = (p, timeId) => {
    const usados = new Set([...pessoas.values()].filter((x) => x.timeId === timeId && !x.saiuEm && x.id !== p.id && x.numero != null).map((x) => x.numero));
    if (p.numero != null && !usados.has(p.numero)) return p.numero;
    for (let i = p.goleiro ? 1 : 2; i <= 99; i++) if (!usados.has(i)) return i;
    return null;
  };

  const lote = db.batch();
  let n = 0;
  for (const [nomeA, sA, nomeB, sB, aplicada] of TROCAS) {
    const a = achar(nomeA), b = achar(nomeB);
    const ta = timeDe(sA), tb = timeDe(sB);
    if (movs.some((m) => m.tipo === 'trocaEntreTimes' && [m.pessoaId, m.substitutoId].includes(a.id))) {
      console.log(`já registrada: ${nomeA} ⇄ ${nomeB}`); continue;
    }
    const esperadoA = aplicada ? tb : ta, esperadoB = aplicada ? ta : tb;
    if (a.timeId !== esperadoA || b.timeId !== esperadoB) throw new Error(`${nomeA} está em ${a.timeId}, ${nomeB} em ${b.timeId}`);
    const numA = a.numero, numB = b.numero;
    if (!aplicada) {
      const novoA = livre(a, tb), novoB = livre(b, ta);
      a.timeId = tb; a.numero = novoA; b.timeId = ta; b.numero = novoB;
      lote.update(t.collection('pessoas').doc(a.id), { timeId: tb, numero: novoA });
      lote.update(t.collection('pessoas').doc(b.id), { timeId: ta, numero: novoB });
      console.log(`move ${a.nome} (${a.id}) ${sA} #${numA} → ${sB} #${novoA}; ${b.nome} (${b.id}) ${sB} #${numB} → ${sA} #${novoB}`);
    }
    const ref = t.collection('movimentacoes').doc(`troca-${a.id}-${b.id}`);
    lote.set(ref, {
      tipo: 'trocaEntreTimes', pessoaId: a.id, timeId: ta, nome: a.nome,
      data: admin.firestore.Timestamp.now(), laudo: false, motivoTroca: null, motivoDesligamento: null,
      substitutoId: b.id, substitutoNome: b.nome, observacoes: null, outroTimeId: tb,
      numeroAntes: numA, outroNumeroAntes: numB,
      registradaEm: admin.firestore.FieldValue.serverTimestamp(),
    });
    n++;
    console.log(`registro ${ref.id}: ${a.nome} (${sA}) ⇄ ${b.nome} (${sB})`);
  }
  for (const s of ['SAS', 'MIL']) {
    const id = timeDe(s);
    const el = [...pessoas.values()].filter((p) => p.timeId === id && !p.saiuEm).sort((x, y) => (x.numero ?? 0) - (y.numero ?? 0));
    console.log(`${s} depois (${el.length}): ${el.map((p) => `${p.numero} ${p.nome}`).join(', ')}`);
  }
  if (gravar && n) await lote.commit();
  console.log(gravar ? `GRAVADO (${n} registros)` : 'Simulação: nada gravado.');
})().catch((e) => { console.error(e); process.exit(1); });
