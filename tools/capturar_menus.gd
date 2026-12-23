extends Node
## Captura cada menu aberto pela vila (janela real, não headless) para
## conferir sobreposição, margens e camadas em 16:9 e 20:9.
##   TM_SAIDA=build/capturas_menus/antes SIZE=1920x1080 godot --path . res://tools/capturar_menus.tscn
## Sem TM_SAIDA, grava em build/capturas_menus/depois. TM_SO=a,b limita aos nomes.
## Sai em português; TM_IDIOMA=en troca.
## Também escreve <saida>/resumo.txt: por menu, o que está visível ao mesmo
## tempo (painéis abertos ao mesmo tempo contam como problema).

func _ready() -> void:
	var jog: ServicoJogador = get_node("/root/Jogador")
	DirAccess.make_dir_recursive_absolute("user://teste_capturar_menus/")
	jog.caminho_save = "user://teste_capturar_menus/jogador.json"
	jog.estado = jog.novo_estado()
	jog.estado["criado_em"] = int(jog.estado["criado_em"]) - 200000
	jog.estado["cavaleiro"]["nivel"] = 12
	jog.estado["cavaleiro"]["nome"] = "Isolda"
	jog.estado["casa"]["nome"] = "Casa de Valcorvo"
	jog.estado["inventario"]["ouro"] = 1234
	jog.estado["inventario"]["gemas"] = 56
	jog.estado["historia"]["vistas"] = jog.cfg_historia()["ordem"].duplicate()
	jog.estado["pve"]["trofeus"] = {"campeao_valdemar": {"em": 1, "torneio": "feira_grande", "revanches": 1}}
	jog.estado["inventario"]["projetos"] = ["vigia"]
	TranslationServer.set_locale(OS.get_environment("TM_IDIOMA") if OS.get_environment("TM_IDIOMA") != "" else "pt_BR")
	_encher(jog)
	var vila: Vila = load("res://game/scenes/village/vila.tscn").instantiate()
	add_child(vila)
	for i in 6:
		await get_tree().process_frame
	var saida := OS.get_environment("TM_SAIDA") if OS.get_environment("TM_SAIDA") != "" else "build/capturas_menus/depois"
	DirAccess.make_dir_recursive_absolute(saida)
	var vista := get_viewport().get_visible_rect().size
	var tag := "%dx%d" % [int(DisplayServer.window_get_size().x), int(DisplayServer.window_get_size().y)]
	var menus := {
		"00_vila": func(): pass,
		"01_painel_predio": func(): vila.tocar_predio("arena"),
		"02_perfil": func(): vila.tela_perfil.abrir(),
		"03_estante": func():
			vila.tela_perfil.abrir()
			vila.tela_perfil.aba = "trofeus"
			vila.tela_perfil.atualizar(),
		"04_equipamentos": func():
			vila.tela_equipamentos.abrir()
			vila.tela_equipamentos.mudar_aba("cavaleiro"),
		"04_equipamentos_pecas": func():
			vila.tela_equipamentos.abrir()
			vila.tela_equipamentos.mudar_aba("cavaleiro")
			vila.tela_equipamentos.abrir_espaco("peitoral")
			for it: Dictionary in jog.itens():
				if it["modelo"].begins_with("peitoral") and it["id"] != jog.estado["equipamento"].get("peitoral", ""):
					vila.tela_equipamentos.selecionar(it["id"]),
		"04_equipamentos_cavalo": func():
			vila.tela_equipamentos.abrir()
			vila.tela_equipamentos.mudar_aba("cavalo"),
		"05_campo_treino": func(): vila.tocar_predio("campo_treino"),
		"06_estabulo": func(): vila.tocar_predio("estabulo"),
		"07_armeiro": func(): vila.tocar_predio("armeiro"),
		"07_armeiro_melhorar": func():
			vila.tela_forja.abrir("armeiro")
			vila.tela_forja.aba = "melhorar"
			vila.tela_forja.montar(),
		"08_ferreiro_fundir": func():
			vila.tela_forja.abrir("ferreiro")
			vila.tela_forja.aba = "fundir"
			vila.tela_forja.montar(),
		"08_ferreiro": func(): vila.tocar_predio("ferreiro"),
		"09_baus": func(): vila.tela_baus.abrir(),
		"10_missoes": func(): vila.tela_missoes.abrir("diarias"),
		"10_missoes_login": func(): vila.tela_missoes.abrir("login"),
		"10_missoes_conquistas": func(): vila.tela_missoes.abrir("conquistas"),
		"11_liga": func(): jog.procurar_adversario(); vila.tela_liga.abrir(),
		"11_liga_defesa": func(): jog.salvar_defesa(); vila.tela_liga.abrir("defesa"),
		"11_liga_ranking": func(): vila.tela_liga.abrir("ranking"),
		"11_liga_temporada": func(): vila.tela_liga.abrir("temporada"),
		"11_liga_campeonato": func(): vila.tela_liga.abrir("campeonato"),
		"12_loja": func(): vila.tela_loja.abrir("ofertas"),
		"12_loja_gemas": func(): vila.tela_loja.abrir("gemas"),
		"12_loja_vip": func(): vila.tela_loja.abrir("vip"),
		"12_loja_passe": func(): vila.tela_loja.abrir("passe"),
		"12_loja_visual": func(): vila.tela_loja.abrir("cosmeticos"),
		"12_loja_materiais": func(): vila.tela_loja.abrir("materiais"),
		"13_social": func(): vila.tela_social.abrir(),
		"14_configuracoes": func(): vila.tela_configuracoes.abrir(),
		"15_habilidades": func(): vila.tela_habilidades.abrir(),
		"16_torneios": func(): vila.tela_torneios.abrir(),
		"16_torneios_chave": func():
			vila.tela_torneios.abrir()
			vila.tela_torneios.torneio = "feira_moinho"
			vila.tela_torneios.montar(),
		"17_ficha": func(): vila.preparar_luta(jog.rival_para_justa("dama_elvira_sangue_real"), Callable(), func(): pass),
		"18_duelo": func(): vila.duelo().mostrar(jog.rival_para_justa("sir_baltasar_escudo_ouro")),
	}
	var so := OS.get_environment("TM_SO").split(",", false)
	var resumo: Array[String] = []
	var nomes: Array = menus.keys()
	nomes.sort()
	for nome: String in nomes:
		if not so.is_empty() and not so.has(nome):
			continue
		_fechar_tudo(vila)
		await get_tree().process_frame
		menus[nome].call()
		for i in 12:
			await get_tree().process_frame
		print("capturando ", nome)
		var abertos := _abertos(vila)
		resumo.append("%s %s: abertos=%s" % [tag, nome, abertos])
		get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [saida, tag, nome])
	var f := FileAccess.open("%s/resumo_%s.txt" % [saida, tag], FileAccess.WRITE)
	f.store_string("\n".join(resumo) + "\n")
	f.close()
	print("CAPTURAS %s %d em %s" % [tag, resumo.size(), saida])
	get_tree().quit()

## Telas e painéis de Interface visíveis agora (menos o topo e o letreiro).
func _abertos(vila: Vila) -> Array:
	var r: Array = []
	for c in vila.get_node("Interface").get_children():
		if c is Control and (c as Control).visible and c.name not in [&"Topo", &"Justar", &"Letreiro", &"Fundo"]:
			r.append(str(c.name))
	return r

func _fechar_tudo(vila: Vila) -> void:
	vila.fechar_painel()
	vila.paineis.fechar_todos()
	vila.janela_oferta.visible = false

## Um save de meio de jogo, para as telas aparecerem cheias (peças, baús,
## materiais, missões andando, passe com nível, uma oferta).
func _encher(jog: ServicoJogador) -> void:
	var inv: Dictionary = jog.estado["inventario"]
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var i := 0
	for id: String in modelos:
		i += 1
		if i % 3 == 0:
			(inv["itens"] as Array).append({"id": "cap%d" % i, "modelo": id, "nivel": i % 7, "durabilidade": int(modelos[id].get("durabilidade_max", 100)) / (1 + i % 2),
				"status": modelos[id].get("status", {}).duplicate(true)})
	for m in [["sucata", 23], ["lingote_ferro", 14], ["lingote_aco", 3], ["couro", 6], ["tecido_nobre", 1], ["ornamento", 1]]:
		inv["materiais"][m[0]] = m[1]
	for t in ["madeira", "ferro", "ouro"]:
		jog.ganhar_bau(t)
	inv["materiais"]["fragmentos"] = 31
	jog.estado["baus"]["chaves"] = 2
	var c: Dictionary = jog.estado["metas"]["contadores"]
	jog.missoes()
	jog._evento("vitoria", 2)
	jog._evento("justa", 5)
	jog._evento("derrubada", 1)
	jog._evento("bau_aberto", 1)
	c["justa"] = 37
	jog.estado["metas"]["login"]["dias"] = 2
	jog._passe_xp(260)
	jog.disparar_oferta("derrota_por_pouco")
