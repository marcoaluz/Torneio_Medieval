class_name BotaoHabilidade
extends Button
## Botão da habilidade ativa (canto inferior direito, no polegar): ícone, nome
## da habilidade e a barra da carga embaixo, que enche durante a Corrida.
## Carregado e ainda não usado, fica dourado e pulsa.

const COR_CARGA := Color("ffd86b")

## 0 a 1.
var carga := 0.0:
	set(v):
		carga = clampf(v, 0.0, 1.0)
		queue_redraw()

func _ready() -> void:
	icon = ArteUi.textura("icone_raio")

func _process(delta: float) -> void:
	var alvo := Vector2.ONE
	if not disabled:
		alvo += Vector2(0.05, 0.05) * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
	pivot_offset = size * 0.5
	scale = scale.lerp(alvo, minf(delta * 12.0, 1.0))

func _draw() -> void:
	var r := Rect2(14, size.y - 17, size.x - 28, 7)
	draw_rect(r.grow(1), Color("160c0b", 0.85))
	if carga > 0.0:
		draw_rect(Rect2(r.position, Vector2(r.size.x * carga, r.size.y)), COR_CARGA)
