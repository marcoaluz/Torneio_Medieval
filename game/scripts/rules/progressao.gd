class_name RegraProgressao
extends RefCounted
## Evolução do cavaleiro e do cavalo (regra pura; o servidor tem o mesmo em
## supabase/functions/_shared/regra/progressao.ts; casos em
## tests/shared/progressao.json).
##   ganho_treino: pontos que um treino dá, pelo valor atual do atributo
##     (treino.json > ganho_por_faixa: [valor a partir do qual vale, pontos]).
##     Começa rápido e fica difícil perto do teto.
##   recompensa_nivel: o que o jogador ganha ao CHEGAR a um nível
##     (progressao.json > recompensa_nivel): ouro, fragmentos e, nos níveis
##     marcados, um baú.

static func ganho_treino(valor: int, faixas: Array) -> int:
	var g := 0
	for f: Array in faixas:
		if valor >= int(f[0]):
			g = int(f[1])
	return g

static func recompensa_nivel(nivel: int, cfg: Dictionary) -> Dictionary:
	if cfg.is_empty() or nivel < 2:
		return {"ouro": 0, "fragmentos": 0, "bau": ""}
	return {"ouro": int(cfg["ouro_base"]) + int(cfg["ouro_por_nivel"]) * nivel,
		"fragmentos": int(cfg["fragmentos_base"]) + nivel / int(cfg["niveis_por_fragmento"]),
		"bau": str(cfg["baus"].get(str(nivel), ""))}
