# Trev.ia — a IA do Calcio Firenze

Cloudflare Worker que conversa com o Gemini em nome do app.

## Como funciona

1. O app manda a conversa para `POST /v1/conversa`, com o atestado do **Firebase App Check** no cabeçalho `X-Firebase-AppCheck`.
2. O Worker confere o atestado (chaves públicas do Google), aplica o limite de perguntas e chama o Gemini com as instruções da Trev.ia e o livro de regras.
3. Quando a IA precisa de um dado (tabela, jogos, suspensos…), o Worker devolve o pedido ao **app**, que executa a ferramenta com os próprios dados e cálculos das telas e chama de novo com o resultado.

## Segurança

- **Única credencial:** `GEMINI_API_KEY`, gravada como *secret* do Cloudflare pelo workflow `.github/workflows/trevia.yml`. Vem de um projeto Google **sem conta de cobrança**: se vazar, só dá acesso à cota gratuita.
- **Sem acesso ao Google Cloud nem ao Firestore:** o Worker não tem conta de serviço. Quem lê os dados é o app, com as mesmas permissões de qualquer torcedor.
- **Só leitura:** nenhuma ferramenta grava ou altera dados.
- **Só o app oficial:** sem App Check válido do projeto `calcio-firenze`, responde 401 sem chamar o Gemini. Sites de fora recebem 403.
- **Limites:** 8 perguntas por minuto por IP, até 4 rodadas de ferramenta por pergunta, textos de até 1.000 caracteres, pedido de até 64 KB.
- **Detector de segredos:** o CI roda o gitleaks em todo push e PR (`.gitleaks.toml`).
- Nunca coloque chave, token ou senha em `wrangler.toml` nem no código: este repositório é público.

## Rodar os testes

```bash
cd trevia
npm ci
npm test
```
