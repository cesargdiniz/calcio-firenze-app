/**
 * Textos de documentos públicos do Google Docs (livro de regras e documentos
 * das Configurações da IA), lidos dos mesmos documentos que a Organização edita. Guardados em
 * memória por 1 hora: edições chegam aa Trev.ia sem publicar nada.
 */
const UMA_HORA = 60 * 60 * 1000;
const LIMITE_CARACTERES = 120_000;

const cache = new Map<string, { texto: string; em: number }>();

export function limparCacheRegras(): void {
  cache.clear();
}

/**
 * Com [emSegundoPlano], um texto vencido é devolvido na hora e atualizado em
 * segundo plano: a pergunta não espera o Google Docs.
 */
export async function textoDoDocumento(
  doc: string | undefined,
  agora: number,
  buscar: typeof fetch = fetch,
  emSegundoPlano?: (p: Promise<unknown>) => void,
): Promise<string | null> {
  if (!doc) return null;
  const guardado = cache.get(doc);
  if (guardado && agora - guardado.em < UMA_HORA) return guardado.texto;
  if (guardado && emSegundoPlano) {
    // Marca como recente já, para não disparar várias atualizações juntas.
    cache.set(doc, { texto: guardado.texto, em: agora - UMA_HORA + 60_000 });
    emSegundoPlano(baixar(doc, agora, buscar, guardado.texto));
    return guardado.texto;
  }
  return baixar(doc, agora, buscar, guardado?.texto);
}

async function baixar(doc: string, agora: number, buscar: typeof fetch, anterior?: string): Promise<string | null> {
  const guardado = anterior === undefined ? undefined : { texto: anterior };
  try {
    const r = await buscar(`https://docs.google.com/document/d/${encodeURIComponent(doc)}/export?format=txt`, {
      redirect: 'follow',
    });
    if (!r.ok) return guardado?.texto ?? null;
    const texto = (await r.text()).slice(0, LIMITE_CARACTERES).trim();
    if (!texto) return guardado?.texto ?? null;
    cache.set(doc, { texto, em: agora });
    return texto;
  } catch {
    return guardado?.texto ?? null;
  }
}

/** Compatibilidade: o livro de regras. */
export const textoDasRegras = textoDoDocumento;
