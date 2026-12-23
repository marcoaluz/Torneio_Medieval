extends SceneTree
## Evolução (regra pura) contra os casos de tests/shared/progressao.json
## (o servidor roda os mesmos) e coerência dos dados do jogo.

var _falhas := 0

func _initialize() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/shared/progressao.json"))
	var ok := true
	for c: Dictionary in d["treino"]:
		ok = ok and RegraProgressao.ganho_treino(int(c["valor"]), d["faixas"]) == int(c["esperado"])
	_checa("ganho do treino por faixa", ok)
	ok = true
	for c: Dictionary in d["niveis"]:
		var r := RegraProgressao.recompensa_nivel(int(c["nivel"]), d["recompensa_nivel"])
		ok = ok and int(r["ouro"]) == int(c["esperado"]["ouro"]) and int(r["fragmentos"]) == int(c["esperado"]["fragmentos"]) and r["bau"] == c["esperado"]["bau"]
	_checa("recompensa de nivel", ok)

	# Dados do jogo.
	var faixas: Array = Balanceamento.carregar("treino")["ganho_por_faixa"]
	var teto := int(Balanceamento.carregar("treino")["teto_atributo"])
	ok = true
	for v in range(1, teto):
		var g := RegraProgressao.ganho_treino(v, faixas)
		ok = ok and g >= 1 and g <= RegraProgressao.ganho_treino(v - 1, faixas)
	_checa("todo treino rende, e nunca mais que o anterior", ok)
	var tipos: Dictionary = Balanceamento.carregar("economia")["baus"]["tipos"]
	var rec: Dictionary = Balanceamento.carregar("progressao")["recompensa_nivel"]
	_checa("baus dos niveis existem", rec["baus"].values().all(func(b): return tipos.has(b)))
	# Toda melhoria aparece em algum status da peça.
	var eco: Dictionary = Balanceamento.carregar("economia")
	var pct := int(eco["forja"]["bonus_status_por_nivel_pct"])
	var parado: Array[String] = []
	var modelos: Dictionary = Balanceamento.carregar("itens")["modelos"]
	for m: String in modelos:
		var st: Dictionary = modelos[m]["status"]
		if st.is_empty() or modelos[m]["raridade"] == "comum":
			continue
		for n in int(eco["melhoria"]["nivel_max"]):
			if RegraForja.status_com_nivel(st, n, pct) == RegraForja.status_com_nivel(st, n + 1, pct):
				parado.append("%s +%d" % [m, n + 1])
	_checa("toda melhoria muda um status (incomum ou melhor) %s" % [parado.slice(0, 5)], parado.is_empty())
	print("PROGRESSAO %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

func _checa(nome: String, ok: bool) -> void:
	print("PROGRESSAO %s %s" % [nome, "OK" if ok else "FALHOU"])
	if not ok:
		_falhas += 1
