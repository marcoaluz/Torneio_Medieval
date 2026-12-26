extends SceneTree
## A guarda do rival na cena real (headless): no começo da Mira o desenho do
## escudo (e o brasão dele) anda o mesmo tanto que a zona da regra, o letreiro
## avisa, o brilho mostra a zona certa e tudo volta ao lugar na passada
## seguinte. E o aviso de quem caiu fora do compasso.

var _falhas := 0

func _initialize() -> void:
	await process_frame
	var jog: ServicoJogador = root.get_node("Jogador")
	DirAccess.make_dir_recursive_absolute("user://teste_guarda/")
	jog.caminho_save = "user://teste_guarda/jogador.json"
	jog.estado = jog.novo_estado()
	var arena: Arena = load("res://game/scenes/arena/arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame
	var c: ControladorJusta = arena.get_node("Justa")
	c.set_process(false)  # o teste passa o tempo na mão
	var escudo := arena.rival.get_node("Visual/Cavaleiro/Escudo") as Node2D
	var brasao := arena.rival.brasao()
	var lugar := escudo.position
	var vistas := {}
	var avisos: Array[String] = []
	c.guarda_mostrada.connect(func(_p, g): avisos.append(g))
	for s in range(1, 12):
		if vistas.size() == 2:
			break
		c.iniciar(s)
		c._cfg["mira"].erase("balanco")  # este teste confere o gesto de arrastar a mira
		_checa("semente %d: escudo no lugar no comeco" % s, escudo.position.is_equal_approx(lugar))
		var n := 0
		while c.fase() != JustaFases.Fase.MIRA and n < 900:
			c._process(1.0 / 30.0)
			n += 1
		var g := c.justa.guarda_rival
		if vistas.has(g):
			continue
		vistas[g] = true
		_checa("a justa avisa a guarda \"%s\"" % g, avisos.back() == g)
		arena.rival.animar("parado")  # o galope balança o brasão uns px por quadro
		var brasao_antes := brasao.global_position - escudo.global_position
		await create_timer(0.35).timeout
		var desl := Vector2(Mira.deslocamento_da_guarda(c.justa.configuracao()["mira"], g, "escudo"))
		_checa("guarda \"%s\": o desenho anda como a zona (%s)" % [g, desl], (escudo.position - lugar).is_equal_approx(desl))
		_checa("o brasao vai junto com o escudo", (brasao.global_position - escudo.global_position).distance_to(brasao_antes) < 1.0)
		var aviso := c.interface.letreiro.visible and c.interface.letreiro.text == c.interface.tr("GUARDA_ALTA")
		_checa("o letreiro avisa so a guarda alta", aviso == (g == "alta") and c.interface.tr("GUARDA_ALTA") != "GUARDA_ALTA")
		if g == "alta":
			c.segurar_mira()
			c._base_mira = Vector2(120, -1290)
			c._alvo_mira = c._base_mira
			c._process(1.0 / 60.0)
			_checa("mirar no elmo coberto brilha o escudo", escudo.modulate != Color.WHITE)
	_checa("viu as duas guardas", vistas.size() == 2)
	arena.rival.restaurar()
	_checa("restaurar baixa o escudo", escudo.position.is_equal_approx(lugar))
	# Na queda, o brasão gira e cai com o escudo mesmo com a animação trocando de quadro.
	arena.rival.animar("parado")
	var no_escudo := escudo.to_local(brasao.global_position)
	arena.rival.cair(0.1, 80.0, 40.0)
	await create_timer(0.2).timeout
	arena.rival.camadas()._posicionar_pontos()
	_checa("na queda o brasao segue preso ao escudo", escudo.to_local(brasao.global_position).distance_to(no_escudo) < 1.0)
	var corpo := arena.rival.get_node("Visual/Cavaleiro") as Node2D
	var onde := corpo.global_position
	arena.rival.position.x += 60.0
	await process_frame  # o sinal vem antes do _process do quadro
	await process_frame
	_checa("no chao fica onde caiu, o cavalo segue", corpo.global_position.distance_to(onde) < 1.0)
	arena.rival.restaurar()
	_checa("restaurar poe o cavaleiro de volta na sela", corpo.position.is_equal_approx(Vector2.ZERO))
	# Compasso: sem tocar no galope, quem cai lê o motivo.
	c.justa.jogador.nova_passada("boa")
	for i in 2000:
		c.justa.jogador.avancar_1ms()
	_checa("sem tocar no galope fica solto na sela", c.interface._solto_na_sela())
	print("GUARDA %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

func _checa(nome: String, ok: bool) -> void:
	print("GUARDA %s %s" % [nome, "OK" if ok else "FALHOU"])
	if not ok:
		_falhas += 1
