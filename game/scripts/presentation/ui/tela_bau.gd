class_name TelaBau
extends Control
## Primeiro baú do início do jogo (GDD: abre na hora, com a primeira peça de
## armadura, que já aparece equipada). A recompensa do tutorial é dada pelo
## serviço Jogador (uma vez só); a tela mostra o baú abrindo, a peça e o
## cavaleiro já com ela. O sistema de baús completo é da 3.14.

var resultado := {}
var _balanco: Tween

const ARTE := "res://game/art/sprites/baus/bau_madeira%s.png"

@onready var _bau: TextureRect = $Palco/Bau
@onready var _texto: Label = $Coluna/Texto
@onready var _seguir: Button = $Coluna/Seguir
@onready var _retrato: CamadasPersonagem = $Palco/Retrato

func _ready() -> void:
	$Faixa/Titulo.text = tr("BAU_TITULO")
	_seguir.text = tr("BAU_SEGUIR")
	_seguir.visible = false
	_retrato.visible = false
	_bau.texture = load(ARTE % "")
	# O baú balança até ser tocado.
	_balanco = create_tween().set_loops()
	for a: float in [-4.0, 4.0, -3.0, 0.0]:
		_balanco.tween_property(_bau, "rotation_degrees", a, 0.09)
	_balanco.tween_interval(0.9)
	_texto.text = tr("BAU_TOQUE_PARA_ABRIR")
	_seguir.pressed.connect(func():
		var f := get_node_or_null("/root/Fluxo") as FluxoTelas
		if f:
			f.concluiu("bau"))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and resultado.is_empty():
		abrir()

## Abre o baú: entrega a recompensa e mostra a peça equipada.
func abrir() -> void:
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if jog == null or not resultado.is_empty():
		return
	resultado = jog.recompensa_tutorial()
	var modelo: String = jog.item(resultado["item"]).get("modelo", "")
	var raridade: String = Balanceamento.carregar("itens")["modelos"].get(modelo, {}).get("raridade", "comum")
	_texto.text = tr("BAU_GANHOU").format({"item": tr("ITEM_" + modelo.to_upper()), "raridade": tr("RARIDADE_" + raridade.to_upper())})
	var t := create_tween()
	if _balanco:
		_balanco.kill()
	_bau.rotation = 0.0
	_bau.texture = load(ARTE % "_aberto")
	var palco := _bau.get_parent() as Control
	var raios := RaiosLuz.new()
	raios.position = Vector2(-100, -20)
	palco.add_child(raios)
	palco.move_child(raios, 0)
	# O baú abre espaço para o cavaleiro; a peça salta de dentro dele.
	t.tween_property(_bau, "position:x", _bau.position.x - 110.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var peca := Ui.quadro(ArteUi.icone_item(modelo), raridade, 112)
	peca.position = Vector2(-160, 20)
	peca.pivot_offset = Vector2(56, 56)
	peca.scale = Vector2.ZERO
	palco.add_child(peca)
	t.tween_property(peca, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(peca, "position:y", -110.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	AparenciaJogador.vestir_camadas(_retrato, jog)
	_retrato.tocar("respirar")
	_retrato.visible = true
	_seguir.visible = true
