class_name PalcoPrevia
extends Control
## Cenário da liça atrás das prévias (criação do cavaleiro, brasão, primeiro
## baú): céu e arquibancada em cima, terra embaixo, na mesma arte da arena.
## O chão começa em `chao_y` (fração da altura). `escuro` apaga o fundo para
## o que está na frente saltar. Os filhos da cena ficam por cima.

@export var chao_y := 0.62
@export var escala := 1.5
@export_range(0.0, 1.0) var escuro := 0.0

const FUNDO := preload("res://game/art/sprites/arena/fundo.png")
const CHAO := preload("res://game/art/sprites/arena/chao.png")
const COR_ESCURO := Color("160c0b")

func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

func _ready() -> void:
	resized.connect(queue_redraw)

func _draw() -> void:
	var y := roundf(size.y * chao_y)
	var hf := FUNDO.get_height() * escala
	draw_rect(Rect2(Vector2.ZERO, size), Color("6cb8e8"))
	var x := roundf((size.x - FUNDO.get_width() * escala) * 0.5)
	draw_texture_rect(FUNDO, Rect2(x, y - hf, FUNDO.get_width() * escala, hf), false)
	draw_texture_rect(CHAO, Rect2(x, y, CHAO.get_width() * escala, CHAO.get_height() * escala), false)
	if escuro > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(COR_ESCURO, escuro))
