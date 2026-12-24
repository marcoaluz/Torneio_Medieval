extends SceneTree
## Ícones das peças nas cores da casa do jogador (ArteUi.material_da_casa),
## selo do canto dentro do quadro (Ui.canto). Save em user://teste_icones/.

var _falhas := 0

func _initialize() -> void:
	await process_frame
	var jog: ServicoJogador = root.get_node("Jogador")
	DirAccess.make_dir_recursive_absolute("user://teste_icones/")
	jog.caminho_save = "user://teste_icones/jogador.json"
	jog.estado = jog.novo_estado()
	jog.estado["cavaleiro"]["nome"] = "Isolda"
	var pal: Dictionary = Balanceamento.ler_json("res://game/data/personagem/paletas.json")["cores_casa"]
	var sem_mascara: Array[String] = []
	for m: String in Balanceamento.ler("itens")["modelos"]:
		var tex := ArteUi.icone_item(m)
		if tex != null and ArteUi.material_da_casa(tex) == null:
			sem_mascara.append(m)
	print("ICONES sem mascara (ficam na cor da arte): %s" % [sem_mascara])
	_checa("quase toda peca tem mascara", sem_mascara.size() <= 1)
	var peito := ArteUi.icone_item("peitoral_escudeiro")
	for cor: String in pal:
		jog.estado["casa"]["cores"]["principal"] = cor
		var usada: PackedColorArray = ArteUi.material_da_casa(peito).get_shader_parameter("cores")
		_checa("cor %s da casa no icone" % cor, usada[1].is_equal_approx(Color(pal[cor])))
	_checa("icone comum da interface sem troca de cor", ArteUi.material_da_casa(ArteUi.textura("icone_ouro")) == null)

	for onde: int in [Control.PRESET_TOP_LEFT, Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]:
		var b := Ui.quadro_toque(peito, "comum", 74)
		root.add_child(b)
		Ui.canto(b, "certo", onde)
		await process_frame
		await process_frame
		var selo := b.get_child(-1) as Control
		_checa("selo %d dentro do quadro" % onde, b.get_global_rect().encloses(selo.get_global_rect()))
		b.queue_free()
	print("ICONES %s" % ("TUDO OK" if _falhas == 0 else "%d FALHAS" % _falhas))
	quit(1 if _falhas > 0 else 0)

func _checa(nome: String, ok: bool) -> void:
	print("ICONES %s %s" % [nome, "OK" if ok else "FALHOU"])
	if not ok:
		_falhas += 1
