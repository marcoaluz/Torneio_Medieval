class_name Tocha
extends Node2D
## Tocha da vila: poste com chama que tremula e luz 2D, acesa à noite
## (AmbienteVila liga e desliga pelo grupo "tocha").

var acesa := false:
	set(v):
		acesa = v
		if _luz:
			_luz.enabled = v
		queue_redraw()

var _luz: PointLight2D
var _t := 0.0

static var _textura_luz: GradientTexture2D

func _ready() -> void:
	add_to_group("tocha")
	var poste := VidaVila.Objeto.new("tocha", Vector2(8, 33))
	poste.show_behind_parent = true
	add_child(poste)
	if _textura_luz == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 0.75, 0.4, 1))
		g.set_color(1, Color(1, 0.6, 0.3, 0))
		_textura_luz = GradientTexture2D.new()
		_textura_luz.gradient = g
		_textura_luz.fill = GradientTexture2D.FILL_RADIAL
		_textura_luz.fill_from = Vector2(0.5, 0.5)
		_textura_luz.fill_to = Vector2(1.0, 0.5)
		_textura_luz.width = 128
		_textura_luz.height = 128
	_luz = PointLight2D.new()
	_luz.texture = _textura_luz
	_luz.texture_scale = 1.6
	_luz.energy = 0.5
	_luz.position = Vector2(0, -20)
	_luz.enabled = acesa
	add_child(_luz)

func _process(delta: float) -> void:
	if not acesa:
		return
	_t += delta
	_luz.energy = 0.48 + 0.07 * sin(_t * 11.0) + 0.04 * sin(_t * 23.0)
	queue_redraw()

func _draw() -> void:
	if acesa:
		var f := 1.0 + 0.2 * sin(_t * 15.0)
		draw_circle(Vector2(0, -21), 4.0 * f, Color(1, 0.55, 0.15))
		draw_circle(Vector2(0, -22), 2.2 * f, Color(1, 0.9, 0.5))
