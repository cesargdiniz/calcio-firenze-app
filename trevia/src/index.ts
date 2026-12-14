/**
 * Trev.ia, a IA do Calcio Firenze.
 *
 * POST /v1/conversa
 *   Cabeçalho X-Firebase-AppCheck: atestado do app (obrigatório).
 *   Corpo: { categoria, perfil, conteudos, fluxo? } no formato do Gemini.
 *   Resposta: { tipo: "texto", texto } ou { tipo: "ferramentas", conteudo }
 *   (o app executa as ferramentas com os próprios dados e chama de novo) ou
 *   { tipo: "erro", mensagem }. Com fluxo: true, vem em NDJSON, uma linha por
 *   pedaço { tipo: "parcial", texto } e, no fim, uma das respostas acima.
 *
 * Segurança: a única credencial é GEMINI_API_KEY (secret do Cloudflare, de um
 * projeto Google sem cobrança). O Worker não lê nem grava o Firestore.
 */
import type { JWTVerifyGetKey } from 'jose';
import { verificarAppCheck } from './appcheck';
import { FERRAMENTAS } from './ferramentas';
import { abrirGemini, lerFluxo, lerResposta, type MotivoErro, type RespostaGemini } from './gemini';
import { instrucoes } from './instrucoes';
import { lerConfiguracao } from './configuracao';
import { textoDasRegras } from './regras';
import { PedidoInvalido, validarPedido, type Conteudo } from './validacao';

/** Valor neutro de assinatura que o Google aceita no lugar de uma de outro modelo. */
export const ASSINATURA_NEUTRA = 'skip_thought_signature_validator';

export function semAssinaturas(conteudos: Conteudo[]): Conteudo[] {
  return conteudos.map((c) => ({
    ...c,
    parts: c.parts.map((p) => ('thoughtSignature' in p && p.thoughtSignature ? { ...p, thoughtSignature: ASSINATURA_NEUTRA } : p)),
  }));
}

export interface Env {
  GEMINI_API_KEY?: string;
  MODELO: string;
  /** Modelo usado quando o principal está sobrecarregado ou sem cota. */
  MODELO_RESERVA?: string;
  FIREBASE_PROJECT_NUMBER: string;
  FIREBASE_PROJECT_ID: string;
  DOC_REGRAS_MASTER?: string;
  ORIGENS: string;
  LIMITE?: { limit(o: { key: string }): Promise<{ success: boolean }> };
}

export interface Dependencias {
  buscar: typeof fetch;
  chavesAppCheck?: JWTVerifyGetKey;
  agora: () => Date;
  /** Tempos máximos até o Google começar a responder (testes usam menores). */
  limitesMs?: { principal: number; ultimo: number };
  /** Registro de tempos (console.log no Cloudflare). */
  registrar?: (linha: Record<string, unknown>) => void;
}

/** Contexto de execução do Cloudflare (só o que usamos). */
export interface Execucao {
  waitUntil(p: Promise<unknown>): void;
}

/**
 * Quando o modelo principal recusa (sobrecarga ou cota), as perguntas vão
 * direto para a reserva por alguns minutos, sem perder tempo tentando de novo.
 */
const PAUSA_DO_PRINCIPAL = 5 * 60 * 1000;
let principalEvitadoAte = 0;

export function reiniciarDisjuntor(): void {
  principalEvitadoAte = 0;
}

const MENSAGENS = {
  invalido: 'Não entendi o pedido. Atualize o app e tente de novo.',
  appCheck: 'Não consegui confirmar que esta é a versão oficial do app. Atualize o app e tente de novo.',
  limite: 'Muitas perguntas seguidas. Espere um minutinho e tente de novo.',
  cota: 'A Trev.ia está atendendo muita gente agora. Tente de novo mais tarde.',
  indisponivel: 'A Trev.ia não conseguiu responder agora. Tente de novo em instantes.',
  bloqueado: 'Não posso responder isso. Pergunte algo sobre o Calcio Firenze!',
};

function cabecalhosCors(origem: string | null, env: Env): Record<string, string> {
  const permitidas = env.ORIGENS.split(',').map((o) => o.trim());
  if (!origem || !permitidas.includes(origem)) return {};
  return {
    'access-control-allow-origin': origem,
    'access-control-allow-methods': 'GET, POST, OPTIONS',
    'access-control-allow-headers': 'content-type, x-firebase-appcheck',
    'access-control-max-age': '86400',
    'access-control-expose-headers': 'server-timing',
    vary: 'Origin',
  };
}

function json(corpo: unknown, status: number, cors: Record<string, string>): Response {
  return new Response(JSON.stringify(corpo), {
    status,
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'no-store',
      'x-content-type-options': 'nosniff',
      ...cors,
    },
  });
}

function hoje(d: Date): string {
  return new Intl.DateTimeFormat('pt-BR', {
    timeZone: 'America/Sao_Paulo',
    weekday: 'long',
    day: '2-digit',
    month: '2-digit',
    year: 'numeric',
    hour: '2-digit',
    minute: '2-digit',
  }).format(d);
}

export function criarTratador(deps: Dependencias) {
  return async function tratar(req: Request, env: Env, ctx?: Execucao): Promise<Response> {
    const inicio = Date.now();
    const url = new URL(req.url);
    const origem = req.headers.get('origin');
    const cors = cabecalhosCors(origem, env);

    // Navegador de um site que não é o nosso: recusa logo.
    if (origem && Object.keys(cors).length === 0) return json({ tipo: 'erro', mensagem: MENSAGENS.invalido }, 403, {});

    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (req.method === 'GET' && url.pathname === '/saude') return json({ ok: true }, 200, cors);
    // Aquecimento: o app chama ao abrir a Trev.ia. Deixa o regulamento na
    // memória e a conexão aberta antes da primeira pergunta. Não chama a IA.
    if (req.method === 'GET' && url.pathname === '/aquecer') {
      const t = Date.now();
      await textoDasRegras(env.DOC_REGRAS_MASTER, deps.agora().getTime(), deps.buscar, ctx ? (p) => ctx.waitUntil(p) : undefined);
      return comTempos(json({ ok: true }, 200, cors), `regulamento;dur=${Date.now() - t}`);
    }
    if (req.method !== 'POST' || url.pathname !== '/v1/conversa') return json({ tipo: 'erro', mensagem: MENSAGENS.invalido }, 404, cors);

    const atestado = req.headers.get('x-firebase-appcheck');
    const app = await verificarAppCheck(
      atestado,
      env.FIREBASE_PROJECT_NUMBER,
      env.FIREBASE_PROJECT_ID,
      deps.chavesAppCheck,
    );
    if (!app) return json({ tipo: 'erro', mensagem: MENSAGENS.appCheck }, 401, cors);
    const tAppCheck = Date.now();

    if (env.LIMITE) {
      const quem = req.headers.get('cf-connecting-ip') ?? 'desconhecido';
      const { success } = await env.LIMITE.limit({ key: quem });
      if (!success) return json({ tipo: 'erro', mensagem: MENSAGENS.limite }, 429, cors);
    }

    let pedido;
    try {
      pedido = validarPedido(await req.text());
    } catch (e) {
      if (e instanceof PedidoInvalido) return json({ tipo: 'erro', mensagem: MENSAGENS.invalido }, 400, cors);
      throw e;
    }

    if (!env.GEMINI_API_KEY) return json({ tipo: 'erro', mensagem: MENSAGENS.indisponivel }, 503, cors);

    const agora = deps.agora();
    const segundoPlano = ctx ? (p: Promise<unknown>) => ctx.waitUntil(p) : undefined;
    // Regulamento e Configurações da IA ao mesmo tempo.
    const [regulamento, configuracao] = await Promise.all([
      pedido.categoria === 'Master'
        ? textoDasRegras(env.DOC_REGRAS_MASTER, agora.getTime(), deps.buscar, segundoPlano)
        : Promise.resolve(null),
      pedido.temporada
        ? lerConfiguracao({
            projetoId: env.FIREBASE_PROJECT_ID,
            temporada: pedido.temporada,
            atestado: atestado!,
            agora: agora.getTime(),
            buscar: deps.buscar,
            emSegundoPlano: segundoPlano,
          })
        : Promise.resolve(null),
    ]);
    const tContexto = Date.now();

    const textoInstrucoes = instrucoes({ categoria: pedido.categoria, perfil: pedido.perfil, quem: pedido.quem, resumo: pedido.resumo, hoje: hoje(agora), regulamento, configuracao });
    // O nível gratuito às vezes responde "alta demanda" (503). Aí usa o modelo
    // reserva, que tem cota própria. As assinaturas de raciocínio são de cada
    // modelo: na reserva vão trocadas pelo valor neutro aceito pelo Google.
    const reserva = env.MODELO_RESERVA ? { modelo: env.MODELO_RESERVA, conteudos: semAssinaturas(pedido.conteudos) } : null;
    const tentativas = [
      ...(Date.now() >= principalEvitadoAte || !reserva ? [{ modelo: env.MODELO, conteudos: pedido.conteudos, principal: true }] : []),
      ...(reserva ? [{ ...reserva, principal: false }] : []),
    ];
    let aberta: Response | null = null;
    let modelo = '';
    let motivo: MotivoErro = 'indisponivel';
    for (const t of tentativas) {
      const a = await abrirGemini(
        { chave: env.GEMINI_API_KEY, modelo: t.modelo, instrucoes: textoInstrucoes, conteudos: t.conteudos, ferramentas: FERRAMENTAS, buscar: deps.buscar },
        pedido.fluxo,
        // Com reserva, o principal tem pouco tempo: lotado, ele pode segurar o pedido.
        t.principal && tentativas.length > 1 ? (deps.limitesMs?.principal ?? 6_000) : (deps.limitesMs?.ultimo ?? 25_000),
      );
      if (a.tipo === 'aberta') {
        aberta = a.resposta;
        modelo = t.modelo;
        break;
      }
      motivo = a.motivo;
      if (t.principal && reserva) principalEvitadoAte = Date.now() + PAUSA_DO_PRINCIPAL;
    }
    const tIa = Date.now();
    const tempos = { appcheck: tAppCheck - inicio, contexto: tContexto - tAppCheck, ia_abrir: tIa - tContexto };
    const serverTiming = Object.entries(tempos)
      .map(([k, v]) => `${k};dur=${v}`)
      .join(', ');
    const registrar = (resultado: string) =>
      (deps.registrar ?? ((l) => console.log(JSON.stringify(l))))({
        trevia: 1,
        modelo: modelo || 'nenhum',
        reserva: !!modelo && modelo !== env.MODELO,
        fluxo: pedido.fluxo,
        resultado,
        ms: { ...tempos, total: Date.now() - inicio },
      });

    const final = (r: RespostaGemini) =>
      r.tipo === 'texto'
        ? { tipo: 'texto', texto: r.texto }
        : r.tipo === 'ferramentas'
          ? { tipo: 'ferramentas', conteudo: r.conteudo }
          : { tipo: 'erro', mensagem: MENSAGENS[r.motivo], repetir: r.motivo !== 'bloqueado' };

    if (!aberta) {
      registrar(`erro:${motivo}`);
      return comTempos(json({ tipo: 'erro', mensagem: MENSAGENS[motivo], repetir: true }, 503, cors), serverTiming);
    }

    if (!pedido.fluxo) {
      const r = await lerResposta(aberta);
      registrar(r.tipo === 'erro' ? `erro:${r.motivo}` : r.tipo);
      const status = r.tipo === 'erro' && r.motivo !== 'bloqueado' ? 503 : 200;
      return comTempos(json(final(r), status, cors), serverTiming);
    }

    // Fluxo: uma linha JSON por pedaço de texto e, no fim, a resposta inteira.
    const { readable, writable } = new TransformStream<Uint8Array, Uint8Array>();
    const escritor = writable.getWriter();
    const codificador = new TextEncoder();
    const escrever = (o: unknown) => escritor.write(codificador.encode(JSON.stringify(o) + '\n'));
    const resposta = aberta;
    const bombear = (async () => {
      try {
        const r = await lerFluxo(resposta, (pedaco) => escrever({ tipo: 'parcial', texto: pedaco }));
        await escrever(final(r));
        registrar(r.tipo === 'erro' ? `erro:${r.motivo}` : r.tipo);
      } catch {
        registrar('erro:fluxo');
        await escrever({ tipo: 'erro', mensagem: MENSAGENS.indisponivel, repetir: true }).catch(() => {});
      } finally {
        await escritor.close().catch(() => {});
      }
    })();
    ctx?.waitUntil(bombear);
    return new Response(readable, {
      status: 200,
      headers: {
        'content-type': 'application/x-ndjson; charset=utf-8',
        'cache-control': 'no-store',
        'x-content-type-options': 'nosniff',
        'server-timing': serverTiming,
        ...cors,
      },
    });
  };
}

function comTempos(r: Response, serverTiming: string): Response {
  r.headers.set('server-timing', serverTiming);
  return r;
}

const tratar = criarTratador({ buscar: (...a) => fetch(...a), agora: () => new Date() });

export default {
  fetch: (req: Request, env: Env, ctx: Execucao) => tratar(req, env, ctx),
};
