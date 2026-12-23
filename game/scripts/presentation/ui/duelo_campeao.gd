class_name DueloCampeao
extends Control
## Tela de duelo antes da justa contra um campeão (e da revanche heroica):
## os dois lados frente a frente, cada um sobre o campo inclinado nas cores e
## com o brasão da sua casa (o jogador à esquerda, o campeão à direita com o
## retrato provocando), o arauto anunciando os dois e a frase de entrada do
## campeão. Os lados entram deslizando; um toque segue para a liça
## (`entrar`). Só apresentação: quem abre decide o que vem depois.

signal entrar

var rival: Dictionary = {}
var _jog: ServicoJogador
var _campos: Campos
var _esq: VBoxContainer
var _dir: VBoxContainer
var _contra: Label
var _arauto: Label
var _frase: Label
var _dica: Label
var _pronto := false

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	theme = load("res://game/scenes/ui/tema_jogo.tres")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_campos = Campos.new()
	_campos.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_campos)
	var col := Ui.coluna(4)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24
	col.offset_right = -24
	col.offset_top = 14
	col.offset_bottom = -12
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var faixa := Ui.cartao()
	faixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arauto = _rotulo("", "Destaque")
	faixa.add_child(_arauto)
	col.add_child(faixa)
	var linha := Ui.linha(12)
	linha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	linha.alignment = BoxContainer.ALIGNMENT_CENTER
	linha.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(linha)
	_esq = _lado("Jogador")
	linha.add_child(_esq)
	var meio := Ui.coluna(0, false)
	meio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	meio.add_child(Ui.icone("lancas", 104))
	_contra = _rotulo("", "Titulo")
	_contra.name = "Contra"
	_contra.autowrap_mode = TextServer.AUTOWRAP_OFF  # uma palavra só: sem quebra
	meio.add_child(_contra)
	linha.add_child(meio)
	_dir = _lado("Campeao")
	linha.add_child(_dir)
	_frase = _rotulo("", "")
	col.add_child(_frase)
	_dica = _rotulo("", "Suave")
	col.add_child(_dica)

func _lado(nome: String) -> VBoxContainer:
	var v := Ui.coluna(4)
	v.name = nome
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v

## Mostra o duelo contra `rv` (como rival_para_justa ou preparar_revanche).
func mostrar(rv: Dictionary) -> void:
	rival = rv
	_pronto = false
	visible = true
	Ui.limpar(_esq)
	Ui.limpar(_dir)
	var nome_j := str(_jog.cavaleiro().get("nome", ""))
	var ret_j := RetratoCabeca.new()
	ret_j.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	var nicho := Panel.new()
	nicho.theme_type_variation = "Nicho"
	nicho.custom_minimum_size = Vector2(180, 180)
	nicho.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	nicho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	nicho.add_child(ret_j)
	_esq.add_child(nicho)
	ret_j.vestir(_jog)  # já na árvore: as camadas se montam
	_esq.add_child(_rotulo(nome_j if nome_j != "" else tr("FICHA_VOCE"), "Titulo"))
	_esq.add_child(_rotulo(str(_jog.casa().get("nome", "")), ""))
	var nome_r := tr(str(rv.get("nome_chave", "")))
	var ret_r := RetratoRival.new()
	ret_r.name = "Retrato"
	ret_r.custom_minimum_size = Vector2(180, 180)
	ret_r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ret_r.mostrar(rv, "debochado", true)
	_dir.add_child(ret_r)
	_dir.add_child(_rotulo(nome_r, "Titulo"))
	var alcunha := tr(str(rv.get("alcunha", ""))) if str(rv.get("alcunha", "")) != "" else ""
	_dir.add_child(_rotulo(alcunha, ""))
	_campos.definir(_jog.casa()["cores"], AparenciaJogador.brasao(_jog), rv.get("casa", {}), rv.get("brasao", {}))
	_contra.text = tr("DUELO_CONTRA")
	var chave := "DUELO_ARAUTO_REVANCHE" if rv.get("revanche", false) else "DUELO_ARAUTO"
	_arauto.text = tr(chave).format({"jogador": nome_j, "campeao": nome_r, "alcunha": alcunha})
	_frase.text = tr(str(rv.get("frase_entrada", ""))) if str(rv.get("frase_entrada", "")) != "" else ""
	_dica.text = tr("DUELO_TOQUE")
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio:
		audio.voz("senhoras_e_senhores")
	# Os campos entram deslizando dos dois lados, depois os cavaleiros e a dica.
	_dica.modulate.a = 0.0
	_esq.modulate.a = 0.0
	_dir.modulate.a = 0.0
	_campos.abertura = 0.0
	var t := create_tween()
	t.tween_property(_campos, "abertura", 1.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(_esq, "modulate:a", 1.0, 0.2)
	t.tween_property(_dir, "modulate:a", 1.0, 0.2)
	t.tween_property(_dica, "modulate:a", 1.0, 0.2)
	t.tween_callback(func(): _pronto = true)

func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var toque: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if toque:
		accept_event()
		seguir()

## Segue para a liça (um toque; antes da entrada terminar, o toque só a completa).
func seguir() -> void:
	if not _pronto:
		_pronto = true
		_campos.abertura = 1.0
		_dica.modulate.a = 1.0
		for lado in [_esq, _dir]:
			lado.modulate.a = 1.0
		return
	visible = false
	entrar.emit()

func _rotulo(texto: String, variacao: String) -> Label:
	var l := Ui.rotulo(texto, variacao)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color("160c0b"))
	return l

## Fundo: dois campos inclinados nas cores das casas, o brasão grande de cada
## uma e a borda dourada no meio. `abertura` 0 = fora da tela, 1 = no lugar.
class Campos extends Control:
	var abertura := 1.0:
		set(v):
			abertura = v
			queue_redraw()
	var _cores := [Color.BLACK, Color.BLACK]
	var _brasoes: Array = [null, null]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	func definir(casa_a: Dictionary, brasao_a: Dictionary, casa_b: Dictionary, brasao_b: Dictionary) -> void:
		var pal: Dictionary = Balanceamento.ler_json(CamadasPersonagem.PALETAS)["cores_casa"]
		_cores = [Color(str(pal.get(casa_a.get("principal", ""), "2c3a5a"))).darkened(0.45),
			Color(str(pal.get(casa_b.get("principal", ""), "4a3a2a"))).darkened(0.45)]
		_brasoes = [GeradorBrasao.textura(brasao_a, Vector2i(48, 60)) if not brasao_a.is_empty() else null,
			GeradorBrasao.textura(brasao_b, Vector2i(48, 60)) if not brasao_b.is_empty() else null]
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("120b0a"))
		var fora := (1.0 - abertura) * size.x * 0.6
		var m := size.x * 0.5
		var inc := 60.0
		var e := PackedVector2Array([Vector2(-fora, 0), Vector2(m + inc - fora, 0), Vector2(m - inc - fora, size.y), Vector2(-fora, size.y)])
		var d := PackedVector2Array([Vector2(m + inc + fora, 0), Vector2(size.x + fora, 0), Vector2(size.x + fora, size.y), Vector2(m - inc + fora, size.y)])
		draw_colored_polygon(e, _cores[0])
		draw_colored_polygon(d, _cores[1])
		var alto := size.y * 0.84
		for i in 2:
			if _brasoes[i]:
				var x := size.x * (0.23 if i == 0 else 0.77) + (-fora if i == 0 else fora)
				draw_texture_rect(_brasoes[i], Rect2(x - alto * 0.4, (size.y - alto) * 0.5, alto * 0.8, alto), false, Color(1, 1, 1, 0.16))
		draw_line(Vector2(m + inc - fora, 0), Vector2(m - inc - fora, size.y), Color("e0a83c"), 4)
		draw_line(Vector2(m + inc + fora, 0), Vector2(m - inc + fora, size.y), Color("8a5d2a"), 4)
