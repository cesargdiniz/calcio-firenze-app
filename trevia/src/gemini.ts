/** Chamada ao Gemini (API gratuita do Google AI Studio). */
import type { DeclaracaoFerramenta } from './ferramentas';
import type { Conteudo, Parte } from './validacao';

export type RespostaGemini =
  | { tipo: 'texto'; texto: string }
  | { tipo: 'ferramentas'; conteudo: Conteudo }
  | { tipo: 'erro'; motivo: 'cota' | 'indisponivel' | 'bloqueado' };

export async function perguntarAoGemini(opcoes: {
  chave: string;
  modelo: string;
  instrucoes: string;
  conteudos: Conteudo[];
  ferramentas: DeclaracaoFerramenta[];
  buscar?: typeof fetch;
}): Promise<RespostaGemini> {
  const buscar = opcoes.buscar ?? fetch;
  let r: Response;
  try {
    r = await buscar(
      `https://generativelanguage.googleapis.com/v1beta/models/${encodeURIComponent(opcoes.modelo)}:generateContent`,
      {
        method: 'POST',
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
  }
  if (r.status === 429) return { tipo: 'erro', motivo: 'cota' };
  if (!r.ok) return { tipo: 'erro', motivo: 'indisponivel' };

  const json = (await r.json()) as {
    candidates?: { content?: { parts?: Parte[] }; finishReason?: string }[];
    promptFeedback?: { blockReason?: string };
  };
  if (json.promptFeedback?.blockReason) return { tipo: 'erro', motivo: 'bloqueado' };
  const partes = json.candidates?.[0]?.content?.parts ?? [];
  const chamadas = partes.filter((p): p is Extract<Parte, { functionCall: unknown }> => 'functionCall' in p);
  if (chamadas.length > 0) return { tipo: 'ferramentas', conteudo: { role: 'model', parts: chamadas } };
  const texto = partes
    .map((p) => ('text' in p ? p.text : ''))
    .join('')
    .trim();
  if (!texto) return { tipo: 'erro', motivo: 'bloqueado' };
  return { tipo: 'texto', texto };
}
