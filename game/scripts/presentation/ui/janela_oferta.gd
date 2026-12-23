class_name JanelaOferta
extends Control
## Janela de oferta (Pacote 3.18, GDD: compra no momento de emoção, sem
## bloquear). Aparece na vila quando o serviço tem uma oferta nova; um toque
## em qualquer lugar fora do quadro (ou no ×) fecha; "Ver" abre a loja.

signal ver(id: String)

var oferta := {}

@onready var _titulo: Label = $Quadro/Coluna/Topo/Titulo
@onready var _texto: Label = $Quadro/Coluna/Texto
@onready var _conteudo: VBoxContainer = $Quadro/Coluna/Conteudo
@onready var _ver: Button = $Quadro/Coluna/Ver
@onready var _fechar: Button = $Quadro/Coluna/Topo/Fechar

func _ready() -> void:
	visible = false
	_ver.pressed.connect(func(): fechar(); ver.emit(oferta.get("id", "")))
	_fechar.pressed.connect(fechar)

func mostrar(o: Dictionary, texto_conteudo: String) -> void:
	oferta = o
	_titulo.text = tr("OFERTA_" + str(o["id"]).to_upper())
	Ui.limpar(_conteudo)
	_conteudo.add_child(Ui.recompensa(o.get("conteudo", {})))
	_texto.text = texto_conteudo if _conteudo.get_child(0).get_child_count() == 0 else ""
	_texto.visible = _texto.text != ""
	_ver.text = "%s · %s" % [tr("OFERTA_VER"), o["preco"]]
	visible = true
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if jog:
		jog.marcar_oferta_vista(o["id"])
	# Entra subindo de leve, sem tapar a vila.
	var q := $Quadro as Control
	q.modulate.a = 0.0
	create_tween().tween_property(q, "modulate:a", 1.0, 0.2)

func fechar() -> void:
	visible = false

func _gui_input(event: InputEvent) -> void:
	if visible and ((event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)):
		fechar()
		accept_event()
