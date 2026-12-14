/**
 * Validação do pedido do app. Tudo que vem do cliente é desconfiável: limita
 * tamanhos, papéis e tipos de parte, para conter custo e abuso.
 */
import { NOMES_FERRAMENTAS } from './ferramentas';

export const LIMITES = {
  bytesPedido: 160_000,
  /** Ficha pública do campeonato montada pelo app. */
  caracteresResumo: 60_000,
  /** Assinatura de raciocínio que o Gemini anexa às chamadas de ferramenta. */
  caracteresAssinatura: 16_000,
  conteudos: 24,
  caracteresTexto: 1_000,
  bytesResultadoFerramenta: 12_000,
  rodadasFerramenta: 4,
};

export const CATEGORIAS = ['Master', 'Super Master', 'Livre'] as const;
export const PERFIS = ['torcedor', 'participante', 'organizacao'] as const;

export type Parte =
  | { text: string; thoughtSignature?: string }
  | { functionCall: { name: string; args?: Record<string, unknown>; id?: string }; thoughtSignature?: string }
  | { functionResponse: { name: string; response: Record<string, unknown>; id?: string } };

export interface Conteudo {
  role: 'user' | 'model';
  parts: Parte[];
}

/** Quem pergunta: primeiro nome, time e papel. Nada mais pessoal. */
export interface QuemPergunta {
  nome?: string;
  time?: string;
  papel?: 'Atleta' | 'Dirigente' | 'Técnico';
}

export const PAPEIS = ['Atleta', 'Dirigente', 'Técnico'] as const;

/** Texto curto de uma linha, sem caracteres de controle nem marcadores. */
function rotuloCurto(v: unknown, max: number): string | undefined {
  if (typeof v !== 'string') return undefined;
  const limpo = v.replace(/[\u0000-\u001f\u007f<>"`]/g, ' ').replace(/\s+/g, ' ').trim();
  return limpo ? limpo.slice(0, max) : undefined;
}

export function quemValido(v: unknown): QuemPergunta | null {
  if (typeof v !== 'object' || v === null) return null;
  const o = v as Record<string, unknown>;
  const q: QuemPergunta = {};
  const nome = rotuloCurto(o.nome, 30);
  const time = rotuloCurto(o.time, 50);
  if (nome) q.nome = nome;
  if (time) q.time = time;
  if (PAPEIS.includes(o.papel as never)) q.papel = o.papel as QuemPergunta['papel'];
  return Object.keys(q).length ? q : null;
}

/** Ficha do campeonato: texto puro, sem os marcadores que delimitam dados. */
export function resumoValido(v: unknown): string | null {
  if (typeof v !== 'string' || !v.trim()) return null;
  if (v.length > LIMITES.caracteresResumo) falha('resumo grande demais');
  return v.replace(/<<<|>>>/g, ' ').replace(/[\u0000-\u0008\u000b-\u001f\u007f]/g, ' ');
}

export interface Pedido {
  /** Responder aos pedaços (NDJSON), para o texto aparecer enquanto é escrito. */
  fluxo: boolean;
  /** Ficha pública do campeonato (tabela, jogos, cartões, artilharia). */
  resumo: string | null;
  /** Primeiro nome, time e papel de quem pergunta (opcional). */
  quem: QuemPergunta | null;
  /** Documento da temporada no Firestore (ex.: master-2027). */
  temporada: string | null;
  categoria: (typeof CATEGORIAS)[number];
  perfil: (typeof PERFIS)[number];
  conteudos: Conteudo[];
}

export class PedidoInvalido extends Error {}

function falha(motivo: string): never {
  throw new PedidoInvalido(motivo);
}

function assinatura(v: unknown): string | undefined {
  if (v === undefined) return undefined;
  if (typeof v !== 'string' || v.length > LIMITES.caracteresAssinatura || !/^[A-Za-z0-9+/=_-]*$/.test(v)) {
    falha('assinatura inválida');
  }
  return v;
}

function parteValida(p: unknown, papel: 'user' | 'model'): Parte {
  if (typeof p !== 'object' || p === null) falha('parte inválida');
  const o = p as Record<string, unknown>;
  // O Gemini devolve "thoughtSignature" junto das falas dele; ela precisa voltar
  // igual na rodada seguinte. Só a vez da IA pode trazer, e só como texto base64.
  const chaves = Object.keys(o).filter((k) => !(papel === 'model' && k === 'thoughtSignature'));
  if (chaves.length !== 1) falha('parte inválida');
  const sig = papel === 'model' ? assinatura(o.thoughtSignature) : undefined;
  const comSig = <T extends object>(x: T): T => (sig ? { ...x, thoughtSignature: sig } : x);
  if (typeof o.text === 'string') {
    if (o.text.length > LIMITES.caracteresTexto * (papel === 'model' ? 4 : 1)) falha('texto longo demais');
    return comSig({ text: o.text });
  }
  if (papel === 'model' && typeof o.functionCall === 'object' && o.functionCall !== null) {
    const fc = o.functionCall as Record<string, unknown>;
    if (typeof fc.name !== 'string' || !NOMES_FERRAMENTAS.has(fc.name)) falha('ferramenta desconhecida');
    const args = typeof fc.args === 'object' && fc.args !== null ? (fc.args as Record<string, unknown>) : {};
    const id = typeof fc.id === 'string' && fc.id.length <= 100 ? { id: fc.id } : {};
    return comSig({ functionCall: { name: fc.name, args, ...id } });
  }
  if (papel === 'user' && typeof o.functionResponse === 'object' && o.functionResponse !== null) {
    const fr = o.functionResponse as Record<string, unknown>;
    if (typeof fr.name !== 'string' || !NOMES_FERRAMENTAS.has(fr.name)) falha('ferramenta desconhecida');
    if (typeof fr.response !== 'object' || fr.response === null) falha('resultado inválido');
    if (JSON.stringify(fr.response).length > LIMITES.bytesResultadoFerramenta) falha('resultado grande demais');
    const id = typeof fr.id === 'string' && fr.id.length <= 100 ? { id: fr.id } : {};
    return { functionResponse: { name: fr.name, response: fr.response as Record<string, unknown>, ...id } };
  }
  return falha('parte inválida');
}

/** Rodadas de ferramenta desde a última pergunta escrita pela pessoa. */
export function rodadasDesdeAPergunta(conteudos: Conteudo[]): number {
  let n = 0;
  for (let i = conteudos.length - 1; i >= 0; i--) {
    const c = conteudos[i];
    if (c.role === 'user' && c.parts.some((p) => 'text' in p)) break;
    if (c.role === 'user' && c.parts.some((p) => 'functionResponse' in p)) n++;
  }
  return n;
}

export function validarPedido(bruto: string): Pedido {
  if (bruto.length > LIMITES.bytesPedido) falha('pedido grande demais');
  let json: unknown;
  try {
    json = JSON.parse(bruto);
  } catch {
    falha('JSON inválido');
  }
  const o = json as Record<string, unknown>;
  if (!CATEGORIAS.includes(o.categoria as never)) falha('categoria inválida');
  if (!PERFIS.includes(o.perfil as never)) falha('perfil inválido');
  if (!Array.isArray(o.conteudos) || o.conteudos.length === 0) falha('sem conversa');
  if (o.conteudos.length > LIMITES.conteudos) falha('conversa longa demais');
  const conteudos: Conteudo[] = o.conteudos.map((c: unknown) => {
    const cc = c as Record<string, unknown>;
    if (cc.role !== 'user' && cc.role !== 'model') falha('papel inválido');
    if (!Array.isArray(cc.parts) || cc.parts.length === 0 || cc.parts.length > 8) falha('partes inválidas');
    return { role: cc.role, parts: cc.parts.map((p) => parteValida(p, cc.role as 'user' | 'model')) };
  });
  if (conteudos[conteudos.length - 1].role !== 'user') falha('a conversa deve terminar na vez da pessoa');
  if (rodadasDesdeAPergunta(conteudos) > LIMITES.rodadasFerramenta) falha('ferramentas demais');
  const temporada = typeof o.temporada === 'string' && /^[a-z0-9-]{3,40}$/.test(o.temporada) ? o.temporada : null;
  return { temporada, fluxo: o.fluxo === true, resumo: resumoValido(o.resumo), quem: quemValido(o.quem), categoria: o.categoria as Pedido['categoria'], perfil: o.perfil as Pedido['perfil'], conteudos };
}
