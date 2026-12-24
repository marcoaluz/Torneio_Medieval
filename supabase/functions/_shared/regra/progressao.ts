// Evolução do cavaleiro e do cavalo. Porte de game/scripts/rules/progressao.gd
// (mesmos casos em tests/shared/progressao.json).
// deno-lint-ignore no-explicit-any
type Dados = Record<string, any>;

/** Pontos que um treino dá, pelo valor atual do atributo (treino.json > ganho_por_faixa). */
export function ganho_treino(valor: number, faixas: number[][]): number {
  let g = 0;
  for (const f of faixas) if (valor >= Math.trunc(f[0])) g = Math.trunc(f[1]);
  return g;
}

/** O que o jogador ganha ao chegar a um nível (progressao.json > recompensa_nivel). */
export function recompensa_nivel(nivel: number, cfg: Dados | undefined): { ouro: number; fragmentos: number; bau: string } {
  if (!cfg || Object.keys(cfg).length === 0 || nivel < 2) return { ouro: 0, fragmentos: 0, bau: "" };
  return {
    ouro: Math.trunc(cfg["ouro_base"]) + Math.trunc(cfg["ouro_por_nivel"]) * nivel,
    fragmentos: Math.trunc(cfg["fragmentos_base"]) + Math.trunc(nivel / Math.trunc(cfg["niveis_por_fragmento"])),
    bau: String(cfg["baus"][String(nivel)] ?? ""),
  };
}
