/**
 * Confere o atestado do Firebase App Check: só o app verdadeiro do Calcio
 * Firenze (loja ou site oficial) consegue um token assinado pelo Google para
 * este projeto. Usa só chaves PÚBLICAS do Google; nenhum segredo.
 */
import { createRemoteJWKSet, jwtVerify, type JWTVerifyGetKey } from 'jose';

export const JWKS_APP_CHECK = 'https://firebaseappcheck.googleapis.com/v1/jwks';

let jwksPadrao: JWTVerifyGetKey | null = null;
function jwks(): JWTVerifyGetKey {
  jwksPadrao ??= createRemoteJWKSet(new URL(JWKS_APP_CHECK));
  return jwksPadrao;
}

export interface AppCheckOk {
  appId: string;
}

/** Devolve o app atestado, ou null se o token não vale. */
export async function verificarAppCheck(
  token: string | null,
  projetoNumero: string,
  projetoId: string,
  chaves: JWTVerifyGetKey = jwks(),
): Promise<AppCheckOk | null> {
  if (!token || token.length > 4_000) return null;
  try {
    const { payload } = await jwtVerify(token, chaves, {
      algorithms: ['RS256'],
      issuer: `https://firebaseappcheck.googleapis.com/${projetoNumero}`,
      audience: [`projects/${projetoNumero}`, `projects/${projetoId}`],
    });
    if (typeof payload.sub !== 'string' || !payload.sub.startsWith(`1:${projetoNumero}:`)) return null;
    return { appId: payload.sub };
  } catch {
    return null;
  }
}
