extends SceneTree
## Guarda do jogador, intenção e finta do rival e firmar na sela (2026-12-25):
## regras e a gravação de referência tests/shared/justa_referencia_guarda_firmar.json
## para o TypeScript (supabase/tests/regra/justa.test.ts).
## Regravar depois de mudar a regra de propósito:
##   TM_GRAVAR=1 timeout 120 bash .claude/skills/run-torneio-medieval/driver.sh script res://tests/rules/guarda_firmar_check.gd

const REFERENCIA := "res://tests/shared/justa_referencia_guarda_firmar.json"
const PEITO := Vector2i(80, -860)
const SEMENTES := 60

var _falhas := 0
var _cfg: Dictionary
var _lado: Dictionary
var _perfis: Dictionary

func _initialize() -> void:
	_cfg = Justa.carregar_configuracao()
	var padrao := Balanceamento.carregar("padrao")
	_lado = {"cavaleiro": padrao["cavaleiro"], "cavalo": padrao["cavalo"]}
	_perfis = Balanceamento.carregar("ia_rival")["perfis"]
	var imp: Dictionary = _cfg["impacto"]

	# Firmar: qualidade pelo tempo até o choque.
	var f: Dictionary = imp["firmar"]
	_checa("firmar perfeito no fim", Impacto.qualidade_firmar(imp, int(f["perfeita_ms"])) == "perfeita")
	_checa("firmar bom na janela", Impacto.qualidade_firmar(imp, int(f["janela_ms"])) == "boa")
	_checa("firmar cedo antes da janela", Impacto.qualidade_firmar(imp, int(f["janela_ms"]) + 1) == "cedo")
	_checa("cedo nao tira nada", Impacto.reducao_firmar(imp, "cedo") == 0 and Impacto.reducao_firmar(imp, "") == 0)

	# Guarda: escudo alto cobre o capacete.
	var cap := IaRival.centro_da_zona(_cfg["mira"], "capacete")
	_checa("escudo alto cobre o capacete", Mira.zona_no_ponto(_cfg["mira"], cap, 50, 0, "alta") == "escudo"
		and Mira.zona_no_ponto(_cfg["mira"], cap, 50, 0) == "capacete")

	# Só na Corrida; trava na Mira. Firmar só depois de soltar.
	var j := Justa.new(_cfg, _lado, _lado, 3, _perfis["equilibrado"])
	j.iniciar()
	_checa("guarda fora da Corrida nao muda", j.definir_guarda(true).is_empty())
	while j.fases.fase != JustaFases.Fase.CORRIDA:
		j.avancar(1)
	_checa("guarda na Corrida", j.definir_guarda(true).size() == 1 and j.guarda_jogador == "alta")
	while j.fases.fase != JustaFases.Fase.MIRA:
		j.avancar(1)
	_checa("guarda travada na Mira", j.definir_guarda(false).is_empty() and j.guarda_jogador == "alta")
	_checa("segurando a lanca nao firma", j.firmar().is_empty())
	j.mirar(PEITO)
	j.soltar()
	var ev := j.firmar()
	_checa("firmar logo depois de soltar e cedo", ev.size() == 1 and ev[0]["qualidade"] == "cedo")
	_checa("so a primeira tentativa conta", j.firmar().is_empty())

	# Efeito medido: firmar perfeito diminui a chance de cair; ler a lança tira capacetes.
	var chance_sem := 0
	var chance_com := 0
	var cap_nunca := 0
	var cap_le := 0
	for s in SEMENTES:
		chance_sem += _primeiro_impacto(_jogar(500 + s, "agressivo", "nunca", -1))["rival"]["chance_derrubar_milesimos"]
		chance_com += _primeiro_impacto(_jogar(500 + s, "agressivo", "nunca", 60))["rival"]["chance_derrubar_milesimos"]
		cap_nunca += _jogar(700 + s, "agressivo", "nunca", -1)["capacetes_rival"]
		cap_le += _jogar(700 + s, "agressivo", "le", -1)["capacetes_rival"]
	print("GUARDA_FIRMAR chance de cair no 1o choque: %d sem firmar, %d firmando (soma de %d)" % [chance_sem, chance_com, SEMENTES])
	print("GUARDA_FIRMAR capacetes do rival: %d sem escudo, %d lendo a lanca" % [cap_nunca, cap_le])
	_checa("firmar diminui a chance de cair", chance_com < chance_sem)
	_checa("ler a lanca e erguer o escudo tira capacetes", cap_le < cap_nunca)

	# Referência para o TypeScript: com escudo, intenção, finta e firmar.
	var perfil: Dictionary = _perfis["equilibrado"].duplicate(true)
	perfil["mira_variar_milesimos"] = 500
	perfil["finta_milesimos"] = 500
	var semente := 900
	for s in SEMENTES:
		var r := _jogar(900 + s, "", "le", 200, perfil)
		var tipos: Array = r["eventos"].map(func(e: String): return e.split("|")[0])
		if tipos.has("finta_rival") and tipos.has("guarda_jogador") and tipos.has("firmou"):
			semente = 900 + s
			break
	var rr := _jogar(semente, "", "le", 200, perfil)
	var ref := {"versao": 1,
		"descricao": "Justa com IA que mostra a intenção pela lança e finta, jogador que ergue o escudo quando a lança mostra o capacete e se firma 200 ms antes do choque.",
		"config": _cfg, "lado_jogador": _lado, "lado_rival": _lado, "perfil": perfil, "semente": semente,
		"entradas": rr["entradas"], "eventos": rr["eventos"]}
	if OS.get_environment("TM_GRAVAR") == "1" or not FileAccess.file_exists(REFERENCIA):
		var fa := FileAccess.open(REFERENCIA, FileAccess.WRITE)
		fa.store_string(JSON.stringify(ref, "\t") + "\n")
		fa.close()
		print("GUARDA_FIRMAR referencia gravada em %s" % REFERENCIA)
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(REFERENCIA))
	var jr := Justa.new(g["config"], g["lado_jogador"], g["lado_rival"], int(g["semente"]), g["perfil"])
	var tipos_ref: Array = g["eventos"].map(func(e: String): return e.split("|")[0])
	_checa("referencia tem finta, escudo e firmar", tipos_ref.has("finta_rival") and tipos_ref.has("guarda_jogador") and tipos_ref.has("firmou"))
	_checa("referencia reproduz", _repetir(jr, g["entradas"]) == g["eventos"])

	print("GUARDA_FIRMAR %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

## Jogador-robô: larga 100 ms depois da bandeira, toca no compasso, ergue o
## escudo (guarda "le": quando a lança do rival mostra o capacete), solta a
## lança no peito no começo da Mira e se firma `firmar_antes` ms antes do choque.
func _jogar(semente: int, nome: String, guarda: String, firmar_antes: int, perfil := {}) -> Dictionary:
	var p: Dictionary = perfil if not perfil.is_empty() else _perfis[nome]
	var j := Justa.new(_cfg, _lado, _lado, semente, p)
	var r := {"eventos": [], "entradas": [], "impactos": [], "capacetes_rival": 0}
	_anotar(r, j.iniciar())
	var soltou := false
	while not j.terminou():
		var t := j.fases.tempo_total_ms
		match j.fases.fase:
			JustaFases.Fase.LARGADA:
				if not j.tocou_largada and j.bandeira_baixou and j.fases.tempo_na_fase_ms == j.bandeira_ms + 100:
					r["entradas"].append([t, "tocar", 0, 0])
					_anotar(r, j.tocar())
			JustaFases.Fase.CORRIDA:
				soltou = false
				var quer := guarda == "sempre" or (guarda == "le" and j.intencao_rival == "capacete")
				if quer != (j.guarda_jogador == "alta"):
					var ev := j.definir_guarda(quer)
					if not ev.is_empty():
						r["entradas"].append([t, "guarda", 1 if quer else 0, 0])
					_anotar(r, ev)
				if j.jogador.t_ms > 0 and j.jogador.t_ms % j.jogador.compasso_ms() == 0:
					r["entradas"].append([t, "tocar", 0, 0])
					_anotar(r, j.tocar())
			JustaFases.Fase.MIRA:
				if not soltou:
					soltou = true
					r["entradas"].append([t, "mirar", PEITO.x, PEITO.y])
					j.mirar(PEITO)
					r["entradas"].append([t, "soltar", 0, 0])
					_anotar(r, j.soltar())
				var antes := j.fases.duracao_ms(JustaFases.Fase.MIRA) - j.fases.tempo_na_fase_ms
				if firmar_antes >= 0 and antes == firmar_antes and j.firmou == "":
					r["entradas"].append([t, "firmar", 0, 0])
					_anotar(r, j.firmar())
		_anotar(r, j.avancar(1))
	return r

func _primeiro_impacto(r: Dictionary) -> Dictionary:
	return r["impactos"][0]

func _repetir(j: Justa, entradas: Array) -> Array:
	var r := {"eventos": [], "entradas": [], "impactos": [], "capacetes_rival": 0}
	_anotar(r, j.iniciar())
	for e: Array in entradas + [[1 << 40, "fim", 0, 0]]:
		while j.fases.tempo_total_ms < int(e[0]) and not j.terminou():
			_anotar(r, j.avancar(int(e[0]) - j.fases.tempo_total_ms))
		if j.terminou():
			break
		match e[1]:
			"tocar": _anotar(r, j.tocar())
			"mirar": j.mirar(Vector2i(int(e[2]), int(e[3])))
			"soltar": _anotar(r, j.soltar())
			"guarda": _anotar(r, j.definir_guarda(int(e[2]) == 1))
			"firmar": _anotar(r, j.firmar())
	return r["eventos"]

func _anotar(r: Dictionary, eventos: Array[Dictionary]) -> void:
	for e in eventos:
		var chaves: Array = e.keys()
		chaves.sort()
		var partes: Array[String] = [str(e["tipo"])]
		for k in chaves:
			if k != "tipo":
				partes.append("%s=%s" % [k, e[k]])
		r["eventos"].append("|".join(partes))
		if e["tipo"] == "impacto":
			r["impactos"].append(e)
			if e["rival"]["zona_final"] == "capacete":
				r["capacetes_rival"] += 1

func _checa(nome: String, ok: bool) -> void:
	if not ok:
		_falhas += 1
	print("GUARDA_FIRMAR %s %s" % [nome, "OK" if ok else "FALHOU"])
