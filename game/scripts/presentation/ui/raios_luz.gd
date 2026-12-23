class_name RaiosLuz
extends Control
## Raios de luz girando atrás de um prêmio (baú aberto, vitória, campeão):
## fatias em pixel art, sem textura. `cor` é a da raridade ou da vitória.

var cor := Color("ffd86b"):
	set(v):
		cor = v
		queue_redraw()
var raios := 12
var giro := 0.25  ## voltas por segundo / 2π
var raio_px := 420.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	if is_visible_in_tree():
		rotation += giro * delta

func _draw() -> void:
	var passo := TAU / raios
	for i in raios:
		var a := i * passo
		var forte := i % 2 == 0
		var larg := passo * (0.34 if forte else 0.2)
		var r := raio_px * (1.0 if forte else 0.72)
		var c := Color(cor, 0.2 if forte else 0.12)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a - larg / 2) * r, Vector2.from_angle(a + larg / 2) * r]), c)
	for k in 3:
		draw_circle(Vector2.ZERO, 90.0 - k * 22.0, Color(cor, 0.08))
