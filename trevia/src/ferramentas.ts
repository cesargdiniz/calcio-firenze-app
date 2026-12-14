/**
 * Ferramentas que a Trev.ia pode pedir. Todas só LEEM dados públicos do
 * campeonato e são executadas pelo próprio app (que já tem os dados e os
 * cálculos das telas). O Worker não acessa o Firestore nem guarda credencial
 * do Google Cloud. Nenhuma ferramenta grava nada.
 */
export interface DeclaracaoFerramenta {
  name: string;
  description: string;
  parameters?: {
    type: 'OBJECT';
    properties: Record<string, { type: 'STRING'; description: string; enum?: string[] }>;
    required?: string[];
  };
}

const time = { type: 'STRING' as const, description: 'Nome do time, como aparece no app (ex.: "Udinese").' };

export const FERRAMENTAS: DeclaracaoFerramenta[] = [
  {
    name: 'tabela_classificacao',
    description: 'Classificação atual da categoria: posição, pontos, jogos, vitórias, empates, derrotas, saldo e gols.',
  },
  {
    name: 'jogos',
    description: 'Lista jogos da categoria: próximos (agendados), resultados já publicados ou os que estão ao vivo agora.',
    parameters: {
      type: 'OBJECT',
      properties: {
        tipo: { type: 'STRING', description: 'Quais jogos.', enum: ['proximos', 'resultados', 'ao_vivo'] },
        time: { ...time, description: 'Opcional: só os jogos deste time.' },
      },
      required: ['tipo'],
    },
  },
  {
    name: 'proximo_adversario',
    description: 'Próximo jogo de um time, com data, hora, local e a situação do adversário (posição, suspensos e pendurados).',
    parameters: { type: 'OBJECT', properties: { time }, required: ['time'] },
  },
  {
    name: 'artilharia',
    description: 'Artilheiros da categoria (gols com autor na súmula; gols de W.O. não contam).',
  },
  {
    name: 'suspensos_e_pendurados',
    description: 'Quem está suspenso, impedido por pendência ou pendurado (2 amarelos) na categoria.',
    parameters: { type: 'OBJECT', properties: { time: { ...time, description: 'Opcional: só deste time.' } } },
  },
  {
    name: 'situacao_do_jogador',
    description:
      'Cartões, gols, suspensão e pendências de um jogador. Sem nome, usa o jogador vinculado a quem pergunta (se houver).',
    parameters: {
      type: 'OBJECT',
      properties: { nome: { type: 'STRING', description: 'Opcional: nome do jogador.' } },
    },
  },
  {
    name: 'elenco',
    description: 'Elenco de um time: jogadores com número da camisa e posição, o técnico e o dirigente.',
    parameters: { type: 'OBJECT', properties: { time }, required: ['time'] },
  },
  {
    name: 'destaques_do_time',
    description: 'Destaques de um time: artilheiros, melhor da partida, campanha e cartões.',
    parameters: { type: 'OBJECT', properties: { time }, required: ['time'] },
  },
  {
    name: 'melhor_ataque_e_defesa',
    description: 'Times com mais gols marcados (melhor ataque) e menos gols sofridos (melhor defesa).',
  },
  {
    name: 'evolucao_na_tabela',
    description: 'Posição de um time na tabela ao fim de cada rodada, por turno.',
    parameters: { type: 'OBJECT', properties: { time }, required: ['time'] },
  },
  {
    name: 'confronto_direto',
    description: 'Jogos entre dois times nesta temporada (resultados e próximos).',
    parameters: {
      type: 'OBJECT',
      properties: {
        time_a: { ...time, description: 'Primeiro time.' },
        time_b: { ...time, description: 'Segundo time.' },
      },
      required: ['time_a', 'time_b'],
    },
  },
  {
    name: 'campeoes_anteriores',
    description: 'Campeões das temporadas anteriores da categoria, com os prêmios individuais.',
  },
];

export const NOMES_FERRAMENTAS = new Set(FERRAMENTAS.map((f) => f.name));
