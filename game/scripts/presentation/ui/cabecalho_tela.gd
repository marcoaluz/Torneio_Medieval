class_name CabecalhoTela
extends HBoxContainer
## Cabeçalho comum das telas: faixa de pano com o título no centro, as
## etiquetas de recursos à esquerda (atualizadas sozinhas) e o X no canto da
## moldura. A tela liga `fechar` e muda `titulo`; `recursos` diz o que mostrar.

signal fechar

const LEITORES := {"ouro": "ouro", "gemas": "gemas", "chaves": "chaves", "fragmentos": "fragmentos"}

var titulo: String:
	set(v):
		titulo = v
		_titulo.text = v

var botao_fechar: Button
var esquerda: HBoxContainer
var direita: HBoxContainer
var _titulo: Label
var _recursos := {}

func _init() -> void:
	custom_minimum_size.y = 64
	add_theme_constant_override("separation", 8)
	esquerda = HBoxContainer.new()
	esquerda.name = "Esquerda"
	esquerda.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	esquerda.add_theme_constant_override("separation", 6)
	add_child(esquerda)
	var faixa := PanelContainer.new()
	faixa.name = "Faixa"
	faixa.theme_type_variation = "Faixa"
	faixa.custom_minimum_size = Vector2(240, 48)
	faixa.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(faixa)
	_titulo = Label.new()
	_titulo.name = "Titulo"
	_titulo.theme_type_variation = "Titulo"
	_titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	faixa.add_child(_titulo)
	direita = HBoxContainer.new()
	direita.name = "Direita"
	direita.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	direita.alignment = BoxContainer.ALIGNMENT_END
	direita.add_theme_constant_override("separation", 6)
	add_child(direita)
	botao_fechar = Button.new()
	botao_fechar.name = "Fechar"
	botao_fechar.focus_mode = Control.FOCUS_NONE
	botao_fechar.theme_type_variation = "BotaoFechar"
	botao_fechar.custom_minimum_size = Vector2(64, 64)
	botao_fechar.icon = ArteUi.textura("icone_fechar")
	botao_fechar.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	botao_fechar.pressed.connect(func(): fechar.emit())
	direita.add_child(botao_fechar)

func _ready() -> void:
	botao_fechar.tooltip_text = tr("PAINEL_FECHAR")

## Etiquetas de recursos à esquerda: "ouro", "gemas", "chaves", "fragmentos".
func recursos(lista: Array) -> void:
	Ui.limpar(esquerda)
	_recursos = {}
	for r: String in lista:
		var c := Ui.chip(Ui.ICONES[r], "0")
		esquerda.add_child(c)
		_recursos[r] = c.find_child("Texto", true, false)
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if jog and not jog.mudou.is_connected(_atualizar):
		jog.mudou.connect(_atualizar)
	_atualizar("")

func _atualizar(_secao: String) -> void:
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if jog == null:
		return
	for r: String in _recursos:
		(_recursos[r] as Label).text = str(int(jog.call(LEITORES[r])))
