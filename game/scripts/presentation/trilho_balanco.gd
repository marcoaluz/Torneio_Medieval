class_name TrilhoBalanco
extends Node2D
## Trilho do balanço da mira (só apresentação): uma faixa vertical ao lado do
## rival, do topo ao pé do balanço, pintada com a zona que a lança acerta em
## cada altura (as cores da MiraVisual) e uma marca na altura da ponta agora.
## A regra decide tudo (Justa.zona_sob); aqui só se desenha o que ela diria.

## Quanto o trilho fica à frente da linha do balanço (px do quadro do rival).
@export var afastar_px := 30.0
@export var largura := 3.0
@export var passo_px := 2  ## altura de cada pedaço pintado (px do quadro)

var controlador: ControladorJusta

func _process(_delta: float) -> void:
	var j := controlador.justa if controlador else null
	visible = j != null and not j.terminou() and j.fases.fase == JustaFases.Fase.MIRA and j.balanco_ativo \
		and controlador.modo != "exibicao"
	if visible:
		queue_redraw()

func _draw() -> void:
	var j := controlador.justa
	var b: Dictionary = j.configuracao()["mira"]["balanco"]
	var vis := controlador.arena.rival.visual()
	var x := int(b["x_px"]) * 10
	var topo := (int(b["centro_y_px"]) - int(b["amplitude_px"])) * 10
	var pe := (int(b["centro_y_px"]) + int(b["amplitude_px"])) * 10
	var lado := float(afastar_px)
	var y := topo
	while y < pe:
		var y2 := mini(y + passo_px * 10, pe)
		var zona := j.zona_sob(Vector2i(x, (y + y2) / 2))
		var cor: Color = MiraVisual.CORES.get(zona if zona != Mira.ERRO else "", MiraVisual.CORES[""])
		cor.a = 0.9 if zona != Mira.ERRO else 0.35
		var a := to_local(vis.to_global(Vector2(lado, y / 10.0)))
		var c := to_local(vis.to_global(Vector2(lado, y2 / 10.0)))
		draw_line(a, c, cor, largura)
		y = y2
	# Marca da ponta: um tracinho que atravessa o trilho, aceso quando travado.
	var p := to_local(vis.to_global(Vector2(lado, j.ponta.y / 10.0)))
	var marca := Color(1, 1, 1, 1) if not j.solto else Color(1.0, 0.95, 0.45, 1)
	draw_line(p + Vector2(-5, 0), p + Vector2(5, 0), marca, 2.0)
