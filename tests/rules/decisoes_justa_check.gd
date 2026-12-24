extends SceneTree
## As quatro fases da justa têm que ser decisões que mudam o resultado, com os
## dados do jogo (não com config embutida): a largada premia quem reage, não
## quem adivinha; nenhum alvo é sempre o certo; o compasso segura na sela; a
## habilidade ativa pesa. Mexeu em galope, mira, impacto ou ia_rival .json e
## caiu aqui? Rode tools/simular_jogador.gd e veja quem passou a dominar.

const ALTO_ABERTO := Vector2i(120, -1290)  ## centro do capacete (décimos de px)

var _falhas := 0

func _initialize() -> void:
	var cfg := Justa.carregar_configuracao()
	_checa("configuracao valida", Justa.validar(cfg) == "")
	_largada(cfg)
	_guarda(cfg)
	_impacto(cfg)
	print("DECISOES %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

func _largada(cfg: Dictionary) -> void:
	var g: Dictionary = cfg["galope"]
	var l: Dictionary = g["largada"]
	_checa("reagir rapido (270 ms) e perfeita", Galope.avaliar_largada(g, true, 270) == "perfeita")
	_checa("reagir normal (330 a 420 ms) e boa", Galope.avaliar_largada(g, true, 330) == "boa" and Galope.avaliar_largada(g, true, 420) == "boa")
	# Tocar sempre no mesmo instante, sem olhar a bandeira: o melhor instante possível.
	var varia := int(l["bandeira_variacao_ms"])
	var melhor := 0
	var ruins := 1000
	for t in range(int(l["bandeira_ms"]), int(l["bandeira_ms"]) + varia + int(l["boa_ms"]), 25):
		var n := {"perfeita": 0, "boa": 0, "ruim": 0}
		for b in range(int(l["bandeira_ms"]), int(l["bandeira_ms"]) + varia + 1, 10):
			n[Galope.avaliar_largada(g, true, t - b)] += 1
		var total: int = n["perfeita"] + n["boa"] + n["ruim"]
		melhor = maxi(melhor, 1000 * int(n["perfeita"]) / total)
		ruins = mini(ruins, 1000 * int(n["ruim"]) / total)
	_checa("adivinhar a bandeira da no maximo 1/3 de perfeitas (%d milesimos)" % melhor, melhor <= 334)
	_checa("adivinhar a bandeira erra pelo menos metade (%d milesimos)" % ruins, ruins >= 500)
	# O cavalo sai logo depois que os dois largaram; sem toque, o teto é a espera.
	for toca: bool in [true, false]:
		var j := _justa(cfg, 7, "equilibrado")
		var ultimo := 0
		var bandeira := 0
		var corrida := -1
		while corrida < 0:
			var ev := j.avancar(1)
			if toca and j.bandeira_baixou and not j.tocou_largada and j.fases.tempo_na_fase_ms == j.bandeira_ms + 300:
				ev.append_array(j.tocar())
			for e in ev:
				match e["tipo"]:
					"bandeira": bandeira = e["t"]
					"largada", "largada_rival": ultimo = maxi(ultimo, int(e["t"])) if e.get("tocou", true) else ultimo
					"fase":
						if e["fase"] == JustaFases.Fase.CORRIDA:
							corrida = e["t"]
		if toca:
			_checa("a corrida comeca logo depois dos dois toques (%d ms)" % (corrida - ultimo),
				corrida - ultimo == int(l["saida_ms"]))
		else:
			_checa("sem toque, a largada nao espera mais que espera_ms (%d ms)" % (corrida - bandeira),
				corrida - bandeira == int(l["espera_ms"]))

func _guarda(cfg: Dictionary) -> void:
	var m: Dictionary = cfg["mira"]
	_checa("escudo no lugar: capacete a vista", Mira.zona_no_ponto(m, ALTO_ABERTO, 50, 0) == "capacete")
	_checa("guarda alta: o escudo cobre o capacete", Mira.zona_no_ponto(m, ALTO_ABERTO, 50, 0, "alta") == "escudo")
	var normal := _area(m, "peito", "")
	var aberto := _area(m, "peito", "alta")
	_checa("guarda alta: o peito fica mais aberto (%d -> %d pontos)" % [normal, aberto], aberto * 100 >= normal * 130)
	var perfis: Dictionary = Balanceamento.carregar("ia_rival")["perfis"]
	for p: String in perfis:
		var alta := {"capacete": 0, "peito": 0, "": 0}
		for golpe: String in alta:
			for s in 400:
				var ia := IaRival.new(perfis[p], IaRival.semente_da_justa(1000 + s))
				if ia.escolher_guarda(golpe) == "alta":
					alta[golpe] += 1
		_checa("%s ergue o escudo as vezes (%d de 400), nunca sempre" % [p, alta[""]], alta[""] >= 40 and alta[""] <= 260)
		if p != "novato":
			_checa("%s aprende a mira: capacete %d, peito %d de 400" % [p, alta["capacete"], alta["peito"]],
				alta["capacete"] > alta[""] + 60 and alta["peito"] < alta[""] - 60)
	# A justa avisa a guarda antes da Mira e usa essa zona.
	var vistas := {}
	for s in 12:
		var j := _justa(cfg, 100 + s, "equilibrado")
		while j.fases.fase != JustaFases.Fase.MIRA:
			for e in j.avancar(10):
				if e["tipo"] == "guarda_rival":
					vistas[e["guarda"]] = true
		_checa("semente %d: a zona da justa segue a guarda \"%s\"" % [100 + s, j.guarda_rival],
			j.zona_sob(ALTO_ABERTO) == ("escudo" if j.guarda_rival == "alta" else "capacete"))
	_checa("as duas guardas aparecem", vistas.has("alta") and vistas.has(""))

func _impacto(cfg: Dictionary) -> void:
	var i: Dictionary = cfg["impacto"]
	var base := _chance(i, {}, {})
	for h: String in i["habilidades"]:
		if i["habilidades"][h]["tipo"] != "ativa":
			continue
		var com := _chance(i, {"habilidades": [{"nome": h, "ativa": true}]}, {})
		_checa("%s pesa na derrubada (%d -> %d milesimos)" % [h, base, com], com - base >= 90)
	var firme := _chance(i, {}, {"ritmo_milesimos": 1000})
	var solto := _chance(i, {}, {"ritmo_milesimos": 0})
	_checa("galopar no compasso segura na sela (%d contra %d milesimos)" % [firme, solto], solto - firme >= 200 and firme > 0)
	var aberto := _chance(i, {}, {"guarda": "alta"})
	_checa("peito aberto derruba mais (%d -> %d milesimos)" % [base, aberto], aberto > base + 50)
	for largada in ["perfeita", "boa", "ruim"]:
		var teto := int(Impacto.derrubada_da_largada(i, largada)["teto_milesimos"])
		var tudo := _chance(i, {"largada": largada, "habilidades": [{"nome": "lanca_do_sol", "ativa": true}]}, {"guarda": "alta", "ritmo_milesimos": 0})
		_checa("tudo a favor nao passa do teto da largada %s (%d de %d)" % [largada, tudo, teto], tudo < teto)

## Chance (milésimos) de um golpe no peito com status médios, sem escudo que bloqueie.
func _chance(cfg: Dictionary, atacante: Dictionary, defensor: Dictionary) -> int:
	var base := {"cavaleiro": {"forca": 50, "precisao": 50, "equilibrio": 50}, "zona": "peito", "velocidade": 100,
		"velocidade_nominal": 100, "ritmo_milesimos": int(cfg["derrubada"]["firmeza"]["neutro_milesimos"]), "largada": "boa"}
	var a := base.duplicate(true)
	a.merge(atacante, true)
	var d := base.duplicate(true)
	d.merge(defensor, true)
	# Semente em que o escudo não bloqueia o golpe do jogador.
	for s in range(1, 60):
		var r := Impacto.resolver(cfg, {"jogador": a, "rival": d}, Aleatorio.new(s))
		if not r["jogador"]["bloqueado"]:
			return int(r["jogador"]["chance_derrubar_milesimos"])
	return -1

func _area(cfg: Dictionary, zona: String, guarda: String) -> int:
	var n := 0
	for x in range(-400, 500, 10):
		for y in range(-1500, -600, 10):
			if Mira.zona_no_ponto(cfg, Vector2i(x, y), 50, 0, guarda) == zona:
				n += 1
	return n

func _justa(cfg: Dictionary, semente: int, perfil: String) -> Justa:
	var pad := Balanceamento.carregar("padrao")
	var j := Justa.new(cfg, Justa.lado_padrao(pad), Justa.lado_padrao(pad), semente, Balanceamento.carregar("ia_rival")["perfis"][perfil])
	j.iniciar()
	return j

func _checa(nome: String, ok: bool) -> void:
	print("DECISOES %s %s" % [nome, "OK" if ok else "FALHOU"])
	if not ok:
		_falhas += 1
