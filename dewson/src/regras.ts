/**
 * Texto do livro de regras, lido do mesmo documento público que o app abre.
 * Guardado em memória por 1 hora: edições da Organização chegam ao Dewson
 * sem publicar nada.
 */
const UMA_HORA = 60 * 60 * 1000;
const LIMITE_CARACTERES = 120_000;

let cache: { doc: string; texto: string; em: number } | null = null;

export function limparCacheRegras(): void {
  cache = null;
}

export async function textoDasRegras(
  doc: string | undefined,
  agora: number,
  buscar: typeof fetch = fetch,
): Promise<string | null> {
  if (!doc) return null;
  if (cache && cache.doc === doc && agora - cache.em < UMA_HORA) return cache.texto;
  try {
    const r = await buscar(`https://docs.google.com/document/d/${encodeURIComponent(doc)}/export?format=txt`, {
      redirect: 'follow',
    });
    if (!r.ok) return cache?.texto ?? null;
    const texto = (await r.text()).slice(0, LIMITE_CARACTERES).trim();
    if (!texto) return cache?.texto ?? null;
    cache = { doc, texto, em: agora };
    return texto;
  } catch {
    return cache?.texto ?? null;
  }
}
