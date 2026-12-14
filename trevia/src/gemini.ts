/** Chamada ao Gemini (API gratuita do Google AI Studio). */
import type { DeclaracaoFerramenta } from './ferramentas';
import type { Conteudo, Parte } from './validacao';

export type MotivoErro = 'cota' | 'indisponivel' | 'bloqueado';

export type RespostaGemini =
  | { tipo: 'texto'; texto: string }
  | { tipo: 'ferramentas'; conteudo: Conteudo }
  | { tipo: 'erro'; motivo: MotivoErro };

export interface OpcoesGemini {
  chave: string;
  modelo: string;
  instrucoes: string;
  conteudos: Conteudo[];
  ferramentas: DeclaracaoFerramenta[];
  buscar?: typeof fetch;
}

/**
 * Abre a chamada ao Gemini e devolve a resposta assim que chegam os
 * cabeçalhos. Com [fluxo], o Google manda o texto aos pedaços (SSE).
 */
export async function abrirGemini(
  opcoes: OpcoesGemini,
  fluxo: boolean,
  /** Tempo máximo até o Google começar a responder. Sobrecarregado, ele às vezes segura o pedido ~40 s antes de recusar. */
  limiteMs = 25_000,
): Promise<{ tipo: 'aberta'; resposta: Response } | { tipo: 'erro'; motivo: MotivoErro }> {
  const buscar = opcoes.buscar ?? fetch;
  const metodo = fluxo ? 'streamGenerateContent?alt=sse' : 'generateContent';
  const controle = new AbortController();
  const relogio = setTimeout(() => controle.abort(), limiteMs);
  let r: Response;
  try {
    r = await buscar(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(opcoes.modelo)}:${metodo}`,
      {
        method: 'POST',
        signal: controle.signal,
        headers: { 'content-type': 'application/json', 'x-goog-api-key': opcoes.chave },
        body: JSON.stringify({
          systemInstruction: { parts: [{ text: opcoes.instrucoes }] },
          contents: opcoes.conteudos,
          tools: [{ functionDeclarations: opcoes.ferramentas }],
          generationConfig: {
            temperature: 0.3,
            // O raciocínio conta no limite de saída; "low" responde em 1 a 3 s.
            maxOutputTokens: 2048,
            thinkingConfig: { thinkingLevel: 'low' },
          },
        }),
      },
    );
  } catch {
    return { tipo: 'erro', motivo: 'indisponivel' };
  } finally {
    clearTimeout(relogio);
  }
  if (r.status === 429) return { tipo: 'erro', motivo: 'cota' };
  if (!r.ok) return { tipo: 'erro', motivo: 'indisponivel' };
  return { tipo: 'aberta', resposta: r };
}

type Pedaco = {
  candidates?: { content?: { parts?: (Parte & { thought?: boolean })[] }; finishReason?: string }[];
  promptFeedback?: { blockReason?: string };
};

/** Junta os pedaços (um ou vários) numa resposta final. */
class Acumulador {
  private texto = '';
  private chamadas: Extract<Parte, { functionCall: unknown }>[] = [];
  private bloqueado = false;

  /** Soma um pedaço e devolve o texto novo dele (para mostrar na hora). */
  somar(p: Pedaco): string {
    if (p.promptFeedback?.blockReason) this.bloqueado = true;
    let novo = '';
    for (const parte of p.candidates?.[0]?.content?.parts ?? []) {
      if ('functionCall' in parte) this.chamadas.push(parte);
      else if ('text' in parte && typeof parte.text === 'string' && !parte.thought) novo += parte.text;
    }
    this.texto += novo;
    return novo;
  }

  final(): RespostaGemini {
    if (this.bloqueado) return { tipo: 'erro', motivo: 'bloqueado' };
    if (this.chamadas.length > 0) return { tipo: 'ferramentas', conteudo: { role: 'model', parts: this.chamadas } };
    const texto = this.texto.trim();
    if (!texto) return { tipo: 'erro', motivo: 'bloqueado' };
    return { tipo: 'texto', texto };
  }
}

/** Resposta inteira de uma chamada sem fluxo. */
export async function lerResposta(r: Response): Promise<RespostaGemini> {
  const a = new Acumulador();
  try {
    a.somar((await r.json()) as Pedaco);
  } catch {
    return { tipo: 'erro', motivo: 'indisponivel' };
  }
  return a.final();
}

/**
 * Lê o fluxo SSE do Gemini. [aoTexto] recebe cada pedaço de texto assim que
 * chega; no fim vem a resposta completa (texto, ferramentas ou erro).
 */
export async function lerFluxo(
  r: Response,
  aoTexto: (pedaco: string) => void | Promise<void>,
  /** Tempo máximo sem chegar nenhum pedaço. */
  silencioMs = 20_000,
): Promise<RespostaGemini> {
  const a = new Acumulador();
  if (!r.body) return lerResposta(r);
  const leitor = r.body.getReader();
  const decodificador = new TextDecoder();
  let resto = '';
  const linha = async (l: string) => {
    if (!l.startsWith('data:')) return;
    const dado = l.slice(5).trim();
    if (!dado || dado === '[DONE]') return;
    try {
      const novo = a.somar(JSON.parse(dado) as Pedaco);
      if (novo) await aoTexto(novo);
    } catch {
      // Pedaço ilegível: ignora e segue.
    }
  };
  try {
    for (;;) {
      let relogio: ReturnType<typeof setTimeout> | undefined;
      const { value, done } = await Promise.race([
        leitor.read(),
        new Promise<never>((_, falhar) => {
          relogio = setTimeout(() => falhar(new Error('silêncio')), silencioMs);
        }),
      ]).finally(() => clearTimeout(relogio));
      if (done) break;
      resto += decodificador.decode(value, { stream: true });
      let i: number;
      while ((i = resto.indexOf('\n')) >= 0) {
        await linha(resto.slice(0, i).replace(/\r$/, ''));
        resto = resto.slice(i + 1);
      }
    }
    resto += decodificador.decode();
    if (resto) await linha(resto.trim());
  } catch {
    leitor.cancel().catch(() => {});
    return { tipo: 'erro', motivo: 'indisponivel' };
  }
  return a.final();
}

/** Atalho sem fluxo (abre e lê tudo). */
export async function perguntarAoGemini(opcoes: OpcoesGemini): Promise<RespostaGemini> {
  const aberta = await abrirGemini(opcoes, false);
  if (aberta.tipo === 'erro') return aberta;
  return lerResposta(aberta.resposta);
}
