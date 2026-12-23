class_name TelaNivel
extends Control
## Festa de subir de nível: estandarte com o número, a recompensa do nível
## (progressao.json > recompensa_nivel, já entregue pelo serviço) e o que ele
## abriu na vila. A vila mostra quando não há outra tela aberta, com os
## níveis de `Jogador.niveis_a_festejar`; dois níveis de uma vez viram uma
## festa só. Montada em código; passa pelo GerenciadorPaineis.

var _jog: ServicoJogador
var _coluna: VBoxContainer
var _quadro: PanelContainer
var _raios: RaiosLuz

func _init() -> void:
	name = "TelaNivel"
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = preload("res://game/scenes/ui/tema_jogo.tres")

func _ready() -> void:
	_jog = get_node_or_null("/root/Jogador")
	_raios = RaiosLuz.new()
	add_child(_raios)
	_raios.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_quadro = PanelContainer.new()
	_quadro.name = "Quadro"
	_quadro.theme_type_variation = &"PainelTela"
	_quadro.custom_minimum_size = Vector2(480, 0)
	var meio := CenterContainer.new()
	meio.name = "Meio"
	meio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	meio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(meio)
	meio.add_child(_quadro)
	_coluna = Ui.coluna(10)
	_quadro.add_child(_coluna)

## Festeja os níveis `niveis` (soma as recompensas; mostra o maior).
func festejar(niveis: Array) -> void:
	if niveis.is_empty():
		return
	Ui.limpar(_coluna)
	var faixa := PanelContainer.new()
	faixa.theme_type_variation = &"Faixa"
	faixa.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var titulo := Ui.rotulo(tr("NIVEL_TITULO").format({"nivel": niveis.max()}), "Titulo")
	titulo.name = "Titulo"
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titulo.autowrap_mode = TextServer.AUTOWRAP_OFF
	faixa.add_child(titulo)
	_coluna.add_child(faixa)
	var total := {"ouro": 0, "fragmentos": 0}
	var baus: Array[String] = []
	for n: int in niveis:
		var r := _jog.recompensa_nivel(n)
		total["ouro"] += int(r["ouro"])
		total["fragmentos"] += int(r["fragmentos"])
		if r["bau"] != "":
			baus.append(r["bau"])
	_coluna.add_child(_centro(Ui.rotulo(tr("NIVEL_RECOMPENSA"), "Destaque")))
	var premios := HFlowContainer.new()
	premios.name = "Premios"
	premios.alignment = FlowContainer.ALIGNMENT_CENTER
	premios.add_theme_constant_override("h_separation", 10)
	premios.add_child(Ui.chip("ouro", "+%d" % total["ouro"], "Destaque"))
	premios.add_child(Ui.chip("fragmentos", "+%d" % total["fragmentos"], "Destaque"))
	for b in baus:
		premios.add_child(Ui.chip("bau", tr("BAU_" + b.to_upper()), "Destaque"))
	_coluna.add_child(premios)
	var novos := novidades(niveis)
	if not novos.is_empty():
		_coluna.add_child(_centro(Ui.rotulo(tr("NIVEL_ABRIU"), "Destaque")))
		for t in novos:
			_coluna.add_child(_centro(Ui.rotulo(t)))
	var ok := Ui.botao(tr("NIVEL_SEGUIR"), "BotaoVerde", "", fechar)
	ok.name = "Seguir"
	ok.custom_minimum_size = Vector2(260, 64)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_coluna.add_child(ok)
	visible = true
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio:
		audio.tocar("subir_nivel")

## O que os níveis abriram: prédios da vila, torneios e o 2º espaço de habilidade.
func novidades(niveis: Array) -> Array[String]:
	var r: Array[String] = []
	var vila: Dictionary = Balanceamento.ler("vila")["predios"]
	var pve := Balanceamento.ler("pve")
	var prog: Dictionary = Balanceamento.ler("progressao")["habilidades"]
	var quantos := 0
	for n: int in niveis:
		for p: String in vila:
			if vila[p] is Dictionary and int(vila[p].get("libera_nivel", 1)) == n:
				r.append(tr("NIVEL_PREDIO").format({"predio": tr("PREDIO_" + p.to_upper())}))
		for t: String in pve["torneios"]:
			if pve["torneios"][t] is Dictionary and int(pve["torneios"][t].get("nivel_minimo", 0)) == n:
				quantos += 1
		if n == int(prog["segundo_espaco_nivel"]):
			r.append(tr("NIVEL_HABILIDADE"))
	if quantos > 0:
		r.append(tr("NIVEL_TORNEIOS").format({"n": quantos}))
	return r

func fechar() -> void:
	visible = false

func _centro(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
