class_name BarraDistancia
extends Control
## Barra de distância da justa (embaixo da tela): a pista inteira, com o
## ícone do jogador saindo da esquerda e o do rival da direita; eles se
## encontram onde os cavaleiros se encontram (não necessariamente no meio:
## quem corre mais anda mais). O compasso do galope é um brilho na própria
## barra (Pacote 1.3: sem barra separada). Não recebe toques.
## Os marcadores IconeJogador e IconeRival são os brasões das casas.

## Posição na pista, 0 = ponta esquerda (largada do jogador), 1 = ponta direita.
var posicao_jogador := 0.0:
	set(v):
		posicao_jogador = clampf(v, 0.0, 1.0)
		_posicionar_icones()
var posicao_rival := 1.0:
	set(v):
		posicao_rival = clampf(v, 0.0, 1.0)
		_posicionar_icones()
## 0 a 1: quanto o compasso está aceso agora.
var brilho := 0.0:
	set(v):
		brilho = clampf(v, 0.0, 1.0)
		queue_redraw()

@export var cor_brilho := Color(1.0, 0.85, 0.45, 1)
@export var cor_acerto := Color(1.0, 0.9, 0.5, 1)
@export var cor_erro := Color(0.75, 0.2, 0.15, 1)
@export var cor_perdido := Color(0.4, 0.4, 0.4, 1)
@export var duracao_lampejo := 0.25

var _lampejo_cor := Color.TRANSPARENT
var _lampejo := 0.0

@onready var icone_jogador: TextureRect = $IconeJogador
@onready var icone_rival: TextureRect = $IconeRival

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in find_children("*", "Control", true, false):
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_posicionar_icones)
	_posicionar_icones()

## Lampejo de resultado do toque: "no_tempo", "fora_do_tempo", "rapido_demais", "perdido".
func lampejar(resultado: String) -> void:
	match resultado:
		"no_tempo": _lampejo_cor = cor_acerto
		"perdido": _lampejo_cor = cor_perdido
		_: _lampejo_cor = cor_erro
	_lampejo = 1.0
	queue_redraw()

func _process(delta: float) -> void:
	if _lampejo > 0.0:
		_lampejo = maxf(_lampejo - delta / duracao_lampejo, 0.0)
		queue_redraw()

## Brasões das casas (os marcadores da pista) e as cores do caminho andado.
func definir_casas(brasao_j: Texture2D, cor_j: Color, brasao_r: Texture2D, cor_r: Color) -> void:
	icone_jogador.texture = brasao_j
	icone_rival.texture = brasao_r
	_cor_j = cor_j.lightened(0.15)
	_cor_r = cor_r.lightened(0.15)
	queue_redraw()

var _cor_j := Color("4a6fb0")
var _cor_r := Color("a8443a")
var _trilho: StyleBox

func _draw() -> void:
	var r := Rect2(0, size.y * 0.5 - 8, size.x, 16)
	if brilho > 0.0:
		draw_rect(r.grow(3), Color(cor_brilho, brilho * 0.8))
	if _trilho == null:
		_trilho = ArteUi.caixa("trilho", Vector2.ZERO, -1, false, true)
	if _trilho:
		draw_style_box(_trilho, r)
	var dentro := r.grow(-4)
	var ej := icone_jogador.position.x + icone_jogador.size.x * 0.5
	var er := icone_rival.position.x + icone_rival.size.x * 0.5
	draw_rect(Rect2(dentro.position, Vector2(maxf(ej - dentro.position.x, 0.0), dentro.size.y)), _cor_j)
	draw_rect(Rect2(Vector2(er, dentro.position.y), Vector2(maxf(dentro.end.x - er, 0.0), dentro.size.y)), _cor_r)
	if _lampejo > 0.0:
		draw_rect(r, Color(_lampejo_cor, _lampejo * 0.6))

func _posicionar_icones() -> void:
	if not is_node_ready():
		return
	# Os ícones ficam dentro da barra e se tocam pelo nariz quando as
	# posições são iguais (o jogador olha para a direita, o rival para a esquerda).
	var wj := icone_jogador.size.x
	var util := maxf(size.x - wj - icone_rival.size.x, 0.0)
	icone_jogador.position = Vector2(posicao_jogador * util, (size.y - icone_jogador.size.y) * 0.5)
	icone_rival.position = Vector2(wj + posicao_rival * util, (size.y - icone_rival.size.y) * 0.5)
	queue_redraw()
