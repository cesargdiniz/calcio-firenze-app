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

export async function textoDoDocumento(
  doc: string | undefined,
  agora: number,
  buscar: typeof fetch = fetch,
): Promise<string | null> {
  if (!doc) return null;
  const guardado = cache.get(doc);
  if (guardado && agora - guardado.em < UMA_HORA) return guardado.texto;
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
