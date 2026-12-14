/**
 * Configurações da Trev.ia, gravadas pela Organização no app (Gestão ›
 * Configurações da IA) em `temporadas/{t}/ia/config`.
 *
 * Leitura pela API REST pública do Firestore, com o atestado do App Check do
 * próprio app que fez a pergunta. O Worker não tem conta de serviço: lê só o
 * que qualquer torcedor do app oficial poderia ler.
 */
import { textoDoDocumento } from './regras';

export interface DocumentoIa {
  titulo: string;
  texto: string;
}

export interface ConfiguracaoIa {
  instrucoes: string;
  documentos: DocumentoIa[];
}

export const LIMITES_CONFIG = {
  instrucoes: 4_000,
  documentos: 8,
  textoPorDocumento: 30_000,
  textoTotal: 60_000,
};

const CINCO_MINUTOS = 5 * 60 * 1000;
const cache = new Map<string, { config: ConfiguracaoIa; em: number }>();

export function limparCacheConfiguracao(): void {
  cache.clear();
}

export const TEMPORADA_VALIDA = /^[a-z0-9-]{3,40}$/;
const ID_GOOGLE_DOC = /^[A-Za-z0-9_-]{20,100}$/;

type ValorFirestore = { stringValue?: string; arrayValue?: { values?: ValorFirestore[] }; mapValue?: { fields?: Record<string, ValorFirestore> } };

function texto(v: ValorFirestore | undefined, max: number): string {
  return typeof v?.stringValue === 'string' ? v.stringValue.slice(0, max) : '';
}

export async function lerConfiguracao(opcoes: {
  projetoId: string;
  temporada: string;
  atestado: string;
  agora: number;
  buscar: typeof fetch;
  /** Com ele, uma configuração vencida vale na hora e é relida em segundo plano. */
  emSegundoPlano?: (p: Promise<unknown>) => void;
}): Promise<ConfiguracaoIa | null> {
  const { temporada, agora, emSegundoPlano } = opcoes;
  if (!TEMPORADA_VALIDA.test(temporada)) return null;
  const guardada = cache.get(temporada);
  if (guardada && agora - guardada.em < CINCO_MINUTOS) return guardada.config;
  if (guardada && emSegundoPlano) {
    cache.set(temporada, { config: guardada.config, em: agora - CINCO_MINUTOS + 30_000 });
    emSegundoPlano(lerDoFirestore(opcoes, guardada));
    return guardada.config;
  }
  return lerDoFirestore(opcoes, guardada);
}

async function lerDoFirestore(
  opcoes: { projetoId: string; temporada: string; atestado: string; agora: number; buscar: typeof fetch },
  guardada: { config: ConfiguracaoIa } | undefined,
): Promise<ConfiguracaoIa | null> {
  const { projetoId, temporada, atestado, agora, buscar } = opcoes;

  let campos: Record<string, ValorFirestore> | undefined;
  try {
    const r = await buscar(
      `https://firestore.googleapis.com/v1/projects/${encodeURIComponent(projetoId)}/databases/(default)/documents/temporadas/${temporada}/ia/config`,
      { headers: { 'x-firebase-appcheck': atestado } },
    );
    if (r.status === 404) {
      const vazia = { instrucoes: '', documentos: [] };
      cache.set(temporada, { config: vazia, em: agora });
      return vazia;
    }
    if (!r.ok) return guardada?.config ?? null;
    campos = ((await r.json()) as { fields?: Record<string, ValorFirestore> }).fields;
  } catch {
    return guardada?.config ?? null;
  }

  const instrucoes = texto(campos?.instrucoes, LIMITES_CONFIG.instrucoes);
  const documentos: DocumentoIa[] = [];
  let total = 0;
  for (const d of (campos?.documentos?.arrayValue?.values ?? []).slice(0, LIMITES_CONFIG.documentos)) {
    const f = d.mapValue?.fields ?? {};
    const titulo = texto(f.titulo, 120) || 'Documento';
    let conteudo = texto(f.texto, LIMITES_CONFIG.textoPorDocumento);
    const doc = texto(f.googleDoc, 120);
    if (!conteudo && ID_GOOGLE_DOC.test(doc)) {
      conteudo = ((await textoDoDocumento(doc, agora, buscar)) ?? '').slice(0, LIMITES_CONFIG.textoPorDocumento);
    }
    if (!conteudo) continue;
    conteudo = conteudo.slice(0, Math.max(0, LIMITES_CONFIG.textoTotal - total));
    if (!conteudo) break;
    total += conteudo.length;
    documentos.push({ titulo, texto: conteudo });
  }
  const config = { instrucoes, documentos };
  cache.set(temporada, { config, em: agora });
  return config;
}
