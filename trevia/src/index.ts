/**
 * Trev.ia, a IA do Calcio Firenze.
 *
 * POST /v1/conversa
 *   Cabeçalho X-Firebase-AppCheck: atestado do app (obrigatório).
 *   Corpo: { categoria, perfil, conteudos } no formato do Gemini.
 *   Resposta: { tipo: "texto", texto } ou { tipo: "ferramentas", conteudo }
 *   (o app executa as ferramentas com os próprios dados e chama de novo) ou
 *   { tipo: "erro", mensagem }.
 *
 * Segurança: a única credencial é GEMINI_API_KEY (secret do Cloudflare, de um
 * projeto Google sem cobrança). O Worker não lê nem grava o Firestore.
 */
import type { JWTVerifyGetKey } from 'jose';
import { verificarAppCheck } from './appcheck';
import { FERRAMENTAS } from './ferramentas';
import { perguntarAoGemini } from './gemini';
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
    'access-control-allow-methods': 'POST, OPTIONS',
    'access-control-allow-headers': 'content-type, x-firebase-appcheck',
    'access-control-max-age': '86400',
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
  return async function tratar(req: Request, env: Env): Promise<Response> {
    const url = new URL(req.url);
    const origem = req.headers.get('origin');
    const cors = cabecalhosCors(origem, env);

    // Navegador de um site que não é o nosso: recusa logo.
    if (origem && Object.keys(cors).length === 0) return json({ tipo: 'erro', mensagem: MENSAGENS.invalido }, 403, {});

    if (req.method === 'OPTIONS') return new Response(null, { status: 204, headers: cors });
    if (req.method === 'GET' && url.pathname === '/saude') return json({ ok: true }, 200, cors);
    if (req.method !== 'POST' || url.pathname !== '/v1/conversa') return json({ tipo: 'erro', mensagem: MENSAGENS.invalido }, 404, cors);

    const atestado = req.headers.get('x-firebase-appcheck');
    const app = await verificarAppCheck(
      atestado,
      env.FIREBASE_PROJECT_NUMBER,
      env.FIREBASE_PROJECT_ID,
      deps.chavesAppCheck,
    );
    if (!app) return json({ tipo: 'erro', mensagem: MENSAGENS.appCheck }, 401, cors);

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
    const regulamento =
      pedido.categoria === 'Master' ? await textoDasRegras(env.DOC_REGRAS_MASTER, agora.getTime(), deps.buscar) : null;
    const configuracao = pedido.temporada
      ? await lerConfiguracao({
          projetoId: env.FIREBASE_PROJECT_ID,
          temporada: pedido.temporada,
          atestado: atestado!,
          agora: agora.getTime(),
          buscar: deps.buscar,
        })
      : null;

    const textoInstrucoes = instrucoes({ categoria: pedido.categoria, perfil: pedido.perfil, quem: pedido.quem, resumo: pedido.resumo, hoje: hoje(agora), regulamento, configuracao });
    // O nível gratuito às vezes responde "alta demanda" (503). Aí tenta o
    // modelo reserva, que tem cota própria. As assinaturas de raciocínio são de
    // cada modelo: na reserva vão trocadas pelo valor neutro aceito pelo Google.
    const tentativas = [
      { modelo: env.MODELO, conteudos: pedido.conteudos },
      ...(env.MODELO_RESERVA ? [{ modelo: env.MODELO_RESERVA, conteudos: semAssinaturas(pedido.conteudos) }] : []),
    ];
    let r: Awaited<ReturnType<typeof perguntarAoGemini>> = { tipo: 'erro', motivo: 'indisponivel' };
    for (const t of tentativas) {
      r = await perguntarAoGemini({
        chave: env.GEMINI_API_KEY,
        modelo: t.modelo,
        instrucoes: textoInstrucoes,
        conteudos: t.conteudos,
        ferramentas: FERRAMENTAS,
        buscar: deps.buscar,
      });
      if (r.tipo !== 'erro' || r.motivo === 'bloqueado') break;
    }

    switch (r.tipo) {
      case 'texto':
        return json({ tipo: 'texto', texto: r.texto }, 200, cors);
      case 'ferramentas':
        return json({ tipo: 'ferramentas', conteudo: r.conteudo }, 200, cors);
      case 'erro':
        return json({ tipo: 'erro', mensagem: MENSAGENS[r.motivo] }, r.motivo === 'bloqueado' ? 200 : 503, cors);
    }
  };
}

const tratar = criarTratador({ buscar: (...a) => fetch(...a), agora: () => new Date() });

export default {
  fetch: (req: Request, env: Env) => tratar(req, env),
};
