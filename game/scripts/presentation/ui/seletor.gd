class_name Seletor
extends HBoxContainer
## Seletor "◀ valor ▶" para listas curtas (corpo, rosto, cabelo, pelagem...).
## `opcoes` = [{valor, texto}]; o texto já vem traduzido por quem monta.

signal mudou(valor: String)

var opcoes: Array = []
var indice := 0

var _anterior: Button
var _rotulo: Label
var _proximo: Button

func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 4)
	_anterior = _seta("seta_esq", -1)
	add_child(_anterior)
	var caixa := Ui.cartao("Apagado")
	caixa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rotulo = Ui.rotulo("")
	_rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caixa.add_child(_rotulo)
	add_child(caixa)
	_proximo = _seta("seta", 1)
	add_child(_proximo)

func _seta(nome_icone: String, delta: int) -> Button:
	var b := Ui.botao("", "", nome_icone, func(): passo(delta))
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return b

func definir_opcoes(lista: Array, valor_inicial := "") -> void:
	opcoes = lista
	indice = 0
	for i in opcoes.size():
		if opcoes[i]["valor"] == valor_inicial:
			indice = i
	_mostrar()

func valor() -> String:
	return opcoes[indice]["valor"] if not opcoes.is_empty() else ""

func escolher(v: String) -> void:
	for i in opcoes.size():
		if opcoes[i]["valor"] == v:
			indice = i
			_mostrar()
			mudou.emit(valor())
			return

func passo(delta: int) -> void:
	if opcoes.is_empty():
		return
	indice = posmod(indice + delta, opcoes.size())
	_mostrar()
	mudou.emit(valor())

func _mostrar() -> void:
	_rotulo.text = opcoes[indice]["texto"] if not opcoes.is_empty() else ""
	var varias := opcoes.size() > 1
	_anterior.disabled = not varias
	_proximo.disabled = not varias
