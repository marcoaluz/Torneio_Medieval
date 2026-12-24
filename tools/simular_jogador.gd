extends SceneTree
## Mede a justa do ponto de vista de quem joga: uma pessoa simulada (reação,
## tremor do dedo e pontaria de gente, não de IA) contra rivais do PvE com os
## mesmos atributos e peças dela. Serve para achar estratégia dominante e
## decisão que não muda nada.
##   $GODOT --headless --path . -s res://tools/simular_jogador.gd
## TM_N = justas por linha (padrão 200). TM_GRUPO = nivel, largada, alvo,
## compasso, habilidade, status, equipada (lista com vírgula; padrão: todos).
##
## Modelo de pessoa (não é balanceamento: descreve quem joga, por isso mora
## aqui). reacao_ms = média e desvio entre a bandeira baixar e o toque chegar ao
## jogo. Reação visual simples em laboratório fica perto de 250 ms; a tela de
## toque soma dezenas de ms. dedo_ms = desvio do toque no compasso; pontaria_px
## = desvio do ponto solto na Mira (px do quadro do rival).

const PESSOAS := {
	"ruim": {"reacao_ms": [420, 90], "dedo_ms": 95, "pula_batida": 0.25, "pontaria_px": 11.0},
	"medio": {"reacao_ms": [330, 50], "dedo_ms": 55, "pula_batida": 0.08, "pontaria_px": 7.0},
	"bom": {"reacao_ms": [270, 32], "dedo_ms": 30, "pula_batida": 0.02, "pontaria_px": 4.0},
}
## Ponto em que cada alvo tem mais chance (px do quadro do rival).
const PONTOS := {"capacete": Vector2(12, -130), "peito": Vector2(14, -85), "escudo": Vector2(4, -102)}
const PONTO_GUARDA_ALTA := Vector2(9, -98)
const RIVAIS := ["escudeiro_tiago", "cavaleiro_duarte", "cavaleiro_negro"]

var _cfg: Dictionary
var _ia: Dictionary
var _pve: Dictionary
var _modelos: Dictionary

func _initialize() -> void:
	_cfg = Justa.carregar_configuracao()
	_ia = Balanceamento.carregar("ia_rival")
	_pve = Balanceamento.carregar("pve")
	_modelos = Balanceamento.carregar("itens")["modelos"]
	var n := int(OS.get_environment("TM_N")) if OS.get_environment("TM_N") != "" else 200
	var g := OS.get_environment("TM_GRUPO")
	var grupos := Array(g.split(",")) if g != "" else ["nivel", "largada", "alvo", "compasso", "habilidade", "status", "equipada"]
	print("grupo | caso | vence | por derrubada | cai | largada P/B/R | zonas C/P/E/cav/erro | pontos por golpe | passadas | virada")
	if "nivel" in grupos:
		for p in PESSOAS:
			_linha("nivel", p, p, {}, n)
	if "largada" in grupos:
		for p in PESSOAS:
			for l in ["reage", "conta", "nao_toca"]:
				_linha("largada", "%s %s" % [p, l], p, {"largada": l}, n)
	if "alvo" in grupos:
		for p in PESSOAS:
			for a in (OS.get_environment("TM_ALVOS").split(",") if OS.get_environment("TM_ALVOS") != "" else ["capacete", "peito", "escudo", "le"]):
				_linha("alvo", "%s %s" % [p, a], p, {"alvo": a}, n)
	if "compasso" in grupos:
		for c in ["pessoa", "perfeito", "parado"]:
			_linha("compasso", "medio %s" % c, "medio", {"compasso": c}, n)
	if "habilidade" in grupos:
		for h in ["cedo", "na_boa_largada", "nunca"]:
			_linha("habilidade", "medio %s" % h, "medio", {"habilidade": h}, n)
	if "status" in grupos:
		# Habilidade contra status: a pessoa boa mais fraca que o rival e a ruim mais forte.
		for d: Array in [["bom", 0], ["bom", -10], ["bom", -20], ["medio", 20], ["ruim", 0], ["ruim", 10], ["ruim", 20]]:
			_linha("status", "%s %+d" % d, d[0], {"status": d[1]}, n)
	if "equipada" in grupos:
		# Qual habilidade levar, contra um rival com cada uma.
		for h in ["", "investida", "golpe_pesado", "bloqueio"]:
			for hr in ["", "investida", "golpe_pesado", "bloqueio"]:
				_linha("equipada", "medio %s x %s" % [h if h != "" else "nenhuma", hr if hr != "" else "nenhuma"], "medio", {"minha": h, "dele": hr}, n)
	quit(0)

func _linha(grupo: String, caso: String, pessoa: String, plano: Dictionary, n: int) -> void:
	var c := {"n": 0, "v": 0, "vk": 0, "k": 0, "larg": {}, "zona": {}, "pts": 0, "golpes": 0, "passadas": 0, "atras": 0, "virou": 0}
	for rid: String in RIVAIS:
		for i in n / RIVAIS.size():
			_jogar(PESSOAS[pessoa], plano, _pve["rivais"][rid], 7000 + i * 7919, c)
	var t := float(c["n"])
	var g := maxf(c["golpes"], 1)
	var pc := func(d: Dictionary, k: String, tot: float) -> int: return roundi(100.0 * d.get(k, 0) / tot)
	print("%s | %s | %d%% | %d%% | %d%% | %d/%d/%d | %d/%d/%d/%d/%d | %.2f | %.2f | %d%%" % [grupo, caso, roundi(100 * c["v"] / t),
		roundi(100 * c["vk"] / t), roundi(100 * c["k"] / t), pc.call(c["larg"], "perfeita", g), pc.call(c["larg"], "boa", g), pc.call(c["larg"], "ruim", g),
		pc.call(c["zona"], "capacete", g), pc.call(c["zona"], "peito", g), pc.call(c["zona"], "escudo", g), pc.call(c["zona"], "cavalo", g), pc.call(c["zona"], "erro", g),
		c["pts"] / g, c["passadas"] / t, roundi(100.0 * c["virou"] / maxf(c["atras"], 1))])

## Uma justa inteira. A pessoa só age pelos caminhos do jogador (tocar, mirar,
## soltar, ativar_habilidade) e só usa o que aparece na tela.
func _jogar(pessoa: Dictionary, plano: Dictionary, r: Dictionary, semente: int, c: Dictionary) -> void:
	var medidor := preload("res://tools/medir_campeoes.gd")
	var lado_r := medidor.lado_do_rival(r, _modelos)
	var lado_j := lado_r.duplicate(true)
	lado_j["habilidade"] = plano.get("minha", "investida")
	for parte in ["cavaleiro", "cavalo"]:
		for k: String in lado_j[parte]:
			lado_j[parte][k] = clampi(int(lado_j[parte][k]) + int(plano.get("status", 0)), 0, 100)
	if plano.has("dele"):
		lado_r["habilidade"] = plano["dele"]
	var acaso := RandomNumberGenerator.new()
	acaso.seed = semente * 31 + 17
	var j := Justa.new(_cfg, lado_j, lado_r, semente, RegraPve.perfil_do_rival(_ia, r))
	var fila: Array = []  # [t, acao, ponto]
	var ev := j.iniciar()
	var atras := false
	var guarda := 0
	while guarda < 4000:
		guarda += 1
		var novos: Array[Dictionary] = []
		for e in ev:
			var agora := int(e["t"])
			match e["tipo"]:
				"bandeira":
					if plano.get("largada", "reage") == "reage":
						fila.append([agora + maxi(roundi(acaso.randfn(pessoa["reacao_ms"][0], pessoa["reacao_ms"][1])), 120), "largar"])
				"largada":
					c["larg"][e["qualidade"]] = int(c["larg"].get(e["qualidade"], 0)) + 1
				"fase":
					match e["fase"]:
						JustaFases.Fase.LARGADA:
							if plano.get("largada", "reage") == "conta":
								# Ignora a bandeira e toca no último instante em que ela pode baixar.
								var l: Dictionary = _cfg["galope"]["largada"]
								fila.append([agora + int(l["bandeira_ms"]) + int(l["bandeira_variacao_ms"]) + roundi(acaso.randfn(0, 25)), "largar"])
						JustaFases.Fase.CORRIDA:
							fila.clear()
							_planejar_galope(fila, agora, j, pessoa, plano, acaso)
						JustaFases.Fase.MIRA:
							fila.clear()
							var pt := _escolher_ponto(j, plano, pessoa)
							pt += Vector2(acaso.randfn(0, pessoa["pontaria_px"]), acaso.randfn(0, pessoa["pontaria_px"]))
							fila.append([agora + 1000, "golpe", pt])
				"impacto":
					c["golpes"] += 1
					var gj: Dictionary = e["jogador"]
					c["zona"][gj["zona"]] = int(c["zona"].get(gj["zona"], 0)) + 1
					c["pts"] += int(gj["pontos"])
				"passada":
					if int(e["passada"]) == 1:
						atras = int(e["pontos_jogador"]) < int(e["pontos_rival"])
				"fim":
					c["n"] += 1
					c["passadas"] += j.fases.passada
					var venceu: bool = e["vencedor"] == JustaFases.Lado.JOGADOR
					if venceu:
						c["v"] += 1
						if e["motivo"] == "derrubada":
							c["vk"] += 1
					elif e["motivo"] == "derrubada":
						c["k"] += 1
					if atras:
						c["atras"] += 1
						c["virou"] += 1 if venceu else 0
		if j.terminou():
			break
		fila.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var t := j.fases.tempo_total_ms
		if not fila.is_empty() and int(fila[0][0]) <= t:
			var f: Array = fila.pop_front()
			match f[1]:
				"largar":
					if j.fases.fase == JustaFases.Fase.LARGADA:
						novos.append_array(j.tocar())
				"tocar":
					if j.fases.fase == JustaFases.Fase.CORRIDA:
						novos.append_array(j.tocar())
				"habilidade":
					novos.append_array(j.ativar_habilidade())
				"golpe":
					j.mirar(Vector2i((f[2] * 10.0).round()))
					novos.append_array(j.soltar())
			ev = novos
			continue
		# Até a próxima ação, mas sem passar de 20 ms para ver os eventos a tempo.
		var passo := 20
		if not fila.is_empty():
			passo = clampi(int(fila[0][0]) - t, 1, 20)
		ev = j.avancar(passo)

func _planejar_galope(fila: Array, agora: int, j: Justa, pessoa: Dictionary, plano: Dictionary, acaso: RandomNumberGenerator) -> void:
	var p := j.jogador.compasso_ms()
	var modo: String = plano.get("compasso", "pessoa")
	for k in range(1, 13):
		if modo == "parado" or (modo == "pessoa" and acaso.randf() < pessoa["pula_batida"]):
			continue
		var desvio := 0 if modo == "perfeito" else roundi(acaso.randfn(0, pessoa["dedo_ms"]))
		fila.append([agora + k * p + desvio, "tocar"])
	var h: String = plano.get("habilidade", "na_boa_largada")
	var ultima := j.fases.passada >= j.fases.total_passadas()
	if h == "cedo" or (h == "na_boa_largada" and (j.qualidade_largada == "perfeita" or ultima)):
		fila.append([agora + 1300, "habilidade"])

func _escolher_ponto(j: Justa, plano: Dictionary, _pessoa: Dictionary) -> Vector2:
	# "le": olha onde está o escudo do rival e mira no que ele deixou aberto.
	if plano.get("alvo", "le") == "le":
		return PONTO_GUARDA_ALTA if j.guarda_rival == "alta" else PONTOS["capacete"]
	return PONTOS.get(plano.get("alvo", "capacete"), PONTOS["capacete"])
