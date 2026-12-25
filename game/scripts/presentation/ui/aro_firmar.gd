class_name AroFirmar
extends Control
## Aro do firmar na sela (só apresentação). Depois de soltar a lança na Mira,
## um anel fecha sobre um círculo fixo até o choque. Quando entra na janela
## (impacto.json > firmar > janela_ms) o círculo acende; na parte perfeita
## (perfeita_ms), acende mais forte. Some quando o jogador já tocou.
## Quem decide o resultado é a regra (Justa.firmar); aqui só se desenha.

## Raio do círculo fixo (px) e quanto o anel começa maior que ele.
@export var raio := 26.0
@export var raio_inicio := 3.0  ## vezes o raio
@export var cor_anel := Color(1.0, 0.95, 0.8, 0.9)
@export var cor_fora := Color(1.0, 1.0, 1.0, 0.35)
@export var cor_janela := Color(1.0, 0.82, 0.3, 0.9)
@export var cor_perfeita := Color(1.0, 0.95, 0.45, 1.0)

var _fracao := 1.0  ## 1 = longe do choque, 0 = no choque
var _estado := "fora"  ## "fora", "janela" ou "perfeita"

## antes_ms: quanto falta para o choque; total_ms: do soltar ao choque.
func acompanhar(antes_ms: int, total_ms: int, janela_ms: int, perfeita_ms: int) -> void:
	_fracao = clampf(float(antes_ms) / maxf(float(total_ms), 1.0), 0.0, 1.0)
	if antes_ms <= perfeita_ms:
		_estado = "perfeita"
	elif antes_ms <= janela_ms:
		_estado = "janela"
	else:
		_estado = "fora"
	queue_redraw()

func _draw() -> void:
	var c := size * 0.5
	var cor_alvo := cor_fora
	match _estado:
		"janela": cor_alvo = cor_janela
		"perfeita": cor_alvo = cor_perfeita
	if _estado != "fora":
		draw_circle(c, raio, Color(cor_alvo, 0.25))
	draw_arc(c, raio, 0.0, TAU, 48, cor_alvo, 4.0 if _estado != "fora" else 2.0, true)
	var r := raio * lerpf(1.0, raio_inicio, _fracao)
	draw_arc(c, r, 0.0, TAU, 48, cor_anel, 2.0, true)
