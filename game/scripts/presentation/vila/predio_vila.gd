class_name PredioVila
extends Node2D
## Um prédio da vila (vista de cima, três quartos). Arte provisória desenhada
## por código: paredes e telhado crescem com o estágio (nível). A arte real sai
## de tools/desenhar_vila.py: a folha de estágios (game/art/sprites/vila/
## <nome>.png, um quadro por estágio), as janelas acesas da noite
## (<nome>_luz.png) e as medidas (game/data/vila/predios_arte.json: centro do
## terreno no quadro, chaminé e recorte). Sem a arte, desenha o provisório.
## Mostra o nome, o balão do timer quando ocupado, o ícone "!" quando algo
## está pronto e o cadeado quando ainda não foi liberado.

const PASTA_ARTE := "res://game/art/sprites/vila/"
const DADOS_ARTE := "res://game/data/vila/predios_arte.json"

var nome := ""
var tamanho := Vector2(120, 80)
var cor_telhado := Color("5c2a22")
var estagios := 4
var nivel := 1:
	set(v):
		nivel = v
		queue_redraw()
var bloqueado := false:
	set(v):
		bloqueado = v
		_marcas()
		queue_redraw()
var pronto := false:
	set(v):
		pronto = v
		_marcas()

## Há ouro e nível para melhorar agora: seta verde ao lado do nome.
var pode_melhorar := false:
	set(v):
		if v != pode_melhorar:
			pode_melhorar = v
			_marcas()

## Estandarte com o brasão da ordem (só a sede da ordem): mastro ao lado da porta,
## travessa e pano com o brasão desenhado pelo GeradorBrasao. Fica escondido sem
## ordem. `_estandarte_chave` evita refazer a textura quando nada mudou.
const ESTANDARTE_BASE := Vector2(54, 42)  ## pé do mastro, a partir do centro do sprite
const ESTANDARTE_BRASAO := Vector2i(22, 28)
var _estandarte: Node2D
var _estandarte_brasao: TextureRect
var _estandarte_chave := ""

@onready var _nome: Label = $Nome
@onready var _balao: Label = $Balao
@onready var _sprite: Sprite2D = $Sprite

func configurar(n: String, dados: Dictionary) -> void:
	nome = n
	position = Vector2(float(dados["posicao"][0]), float(dados["posicao"][1]))
	tamanho = Vector2(float(dados["tamanho"][0]), float(dados["tamanho"][1]))
	cor_telhado = Color(dados["cor_telhado"])
	estagios = int(dados["estagios"])
	var arte := PASTA_ARTE + n + ".png"
	if ResourceLoader.exists(arte):
		_sprite.texture = load(arte)
		_sprite.hframes = estagios
		_encaixar_arte()
	_texto_nome()
	_vestir_rotulos()

## Janelas acesas (AmbienteVila liga à noite, pelo grupo "janela_vila").
var acesa := false:
	set(v):
		acesa = v
		if _luz:
			_luz.visible = v and not bloqueado

var _medidas := {}
var _luz: Sprite2D
var _fumaca: CPUParticles2D

## Põe o centro do terreno desenhado `centro_do_terreno_y` abaixo da posição do
## prédio (o mesmo que tools/desenhar_mapa.py usa para o chão), com a camada das
## janelas acesas e a fumaça da chaminé.
func _encaixar_arte() -> void:
	var arte: Dictionary = Balanceamento.ler_json(DADOS_ARTE)
	var amb: Dictionary = Balanceamento.ler_json(AmbienteVila.DADOS)
	_medidas = arte["predios"].get(nome, {})
	_sprite.centered = false
	_sprite.offset = Vector2(-float(arte["chao"][0]), float(amb["chao"]["centro_do_terreno_y"]) - float(arte["chao"][1]))
	add_to_group("janela_vila")
	var luz := PASTA_ARTE + nome + "_luz.png"
	if ResourceLoader.exists(luz):
		_luz = Sprite2D.new()
		_luz.name = "Luz"
		_luz.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_luz.texture = load(luz)
		_luz.hframes = estagios
		_luz.centered = false
		_luz.offset = _sprite.offset
		_luz.modulate = Color(1, 1, 1, 0.85)
		_luz.visible = acesa
		_sprite.add_sibling(_luz)
	_fumaca = Fumaca.criar(amb["fumaca"], OpcoesAcessibilidade.fator(self))
	add_child(_fumaca)

## Nome e balão em etiquetas do tema (legíveis sobre o chão e os aldeões),
## centradas no prédio; o selo "!" e a seta de melhoria vão no canto da etiqueta.
func _vestir_rotulos() -> void:
	var tema: Theme = load("res://game/scenes/ui/tema_jogo.tres")
	for l: Label in [_nome, _balao]:
		l.theme = tema
		var caixa := ArteUi.caixa("chip", Vector2(8, 0), -1, false, true)
		if caixa:
			caixa.content_margin_bottom = 2
			l.add_theme_stylebox_override("normal", caixa)
		l.grow_horizontal = Control.GROW_DIRECTION_BOTH
		l.offset_left = 0.0
		l.offset_right = 0.0
	_nome.offset_top = tamanho.y * 0.5 + 2
	_nome.offset_bottom = _nome.offset_top
	_balao.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_balao.offset_top = -tamanho.y * 0.5 - 4
	_balao.offset_bottom = _balao.offset_top
	_selo = Ui.selo("!")
	_selo.theme = tema
	_selo.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_selo.offset_top = -14
	_selo.offset_left = -10
	_selo.offset_right = 14
	_nome.add_child(_selo)
	_seta = Ui.icone("melhorar", 24)
	_seta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_seta.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_seta.offset_left = 2
	_seta.offset_right = 26
	_seta.offset_top = -13
	_seta.offset_bottom = 11
	_nome.add_child(_seta)
	_cadeado = Sprite2D.new()
	_cadeado.texture = ArteUi.textura("icone_cadeado")
	_cadeado.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _cadeado.texture:
		_cadeado.scale = Vector2.ONE * 40.0 / _cadeado.texture.get_width()
	_cadeado.position = Vector2(0, -34)
	_cadeado.z_index = 25
	add_child(_cadeado)
	_marcas()

var _cadeado: Sprite2D
var _selo: Control
var _seta: Control

func _marcas() -> void:
	if _selo:
		_cadeado.visible = bloqueado
		_balao.offset_top = 10.0 if bloqueado else -tamanho.y * 0.5 - 4
		_balao.offset_bottom = _balao.offset_top
		_selo.visible = pronto
		_seta.visible = pode_melhorar and not pronto and not bloqueado

## Quadro do estágio atual, para o painel do prédio.
func figura() -> Texture2D:
	if _sprite.texture == null:
		return null
	var a := AtlasTexture.new()
	a.atlas = _sprite.texture
	var w := _sprite.texture.get_width() / estagios
	a.region = Rect2(estagio() * w, 0, w, _sprite.texture.get_height())
	if _medidas.has("recorte"):  # só o desenho, sem o vazio em volta
		var c: Array = _medidas["recorte"][estagio()]
		a.region = Rect2(estagio() * w + float(c[0]), float(c[1]), float(c[2]), float(c[3]))
	return a

## Tamanho dos textos do prédio (nome e balão do timer) em px do mapa: a vila
## é vista com zoom, então o tamanho lido na tela é `px` vezes o zoom.
func ajustar_rotulos(px: int) -> void:
	for l: Label in [$Nome, $Balao]:
		l.add_theme_font_size_override("font_size", px)

func _texto_nome() -> void:
	if _nome:
		_nome.text = tr("PREDIO_" + nome.to_upper())

## O idioma mudou com a vila aberta (Configurações): refaz a legenda.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_texto_nome()

## Brasão da ordem na fachada ({} esconde). Só vale para a sede da ordem.
func aplicar_brasao(brasao: Dictionary) -> void:
	if nome != "guilda":
		return
	var chave := JSON.stringify(brasao, "", true)
	if chave == _estandarte_chave:
		return
	_estandarte_chave = chave
	if brasao.is_empty():
		if _estandarte:
			_estandarte.visible = false
		return
	if _estandarte == null:
		_montar_estandarte()
	_estandarte_brasao.texture = GeradorBrasao.textura(brasao, ESTANDARTE_BRASAO)
	_estandarte.visible = true

func _montar_estandarte() -> void:
	_estandarte = Node2D.new()
	_estandarte.name = "Estandarte"
	_estandarte.position = ESTANDARTE_BASE
	_estandarte.z_index = 5
	add_child(_estandarte)
	var madeira := Color(0.24, 0.16, 0.1)
	var pano := Color(0.1, 0.07, 0.06)
	var mastro := _retangulo(Rect2(-1, -72, 3, 72), madeira)
	var travessa := _retangulo(Rect2(-17, -70, 34, 3), madeira.lightened(0.1))
	var fundo := _retangulo(Rect2(-14, -67, 28, 38), pano)
	var ponta := _retangulo(Rect2(-14, -29, 28, 3), pano.lightened(0.15))
	for n: ColorRect in [mastro, travessa, fundo, ponta]:
		_estandarte.add_child(n)
	_estandarte_brasao = TextureRect.new()
	_estandarte_brasao.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_estandarte_brasao.position = Vector2(-11, -64)
	_estandarte_brasao.size = Vector2(ESTANDARTE_BRASAO)
	_estandarte_brasao.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_estandarte.add_child(_estandarte_brasao)

func _retangulo(r: Rect2, cor: Color) -> ColorRect:
	var c := ColorRect.new()
	c.position = r.position
	c.size = r.size
	c.color = cor
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

## Estágio visual (0 a estagios-1) para o nível atual.
func estagio() -> int:
	return clampi(nivel - 1, 0, estagios - 1)

## Mostra o tempo restante no balão ("" esconde).
func mostrar_timer(texto: String) -> void:
	_balao.text = texto
	_balao.visible = texto != ""

## Prédio ainda fechado: cadeado no meio e o nível que abre no balão.
func mostrar_cadeado(texto: String) -> void:
	mostrar_timer(texto)

func retangulo() -> Rect2:
	return Rect2(position - tamanho * 0.5, tamanho)

func _process(_delta: float) -> void:
	if _sprite.texture:
		_sprite.frame = estagio()
		_sprite.modulate = Color(0.55, 0.55, 0.62) if bloqueado else Color.WHITE
		if _luz:
			_luz.frame = estagio()
			_luz.visible = acesa and not bloqueado
		if _fumaca:
			var p: Variant = _medidas["fumaca"][estagio()] if _medidas.has("fumaca") else null
			_fumaca.visible = p != null and not bloqueado
			if p != null:
				_fumaca.position = _sprite.offset + Vector2(float(p[0]), float(p[1]))

func _draw() -> void:
	if _sprite.texture:
		return
	var e := estagio()
	var w := tamanho.x * (0.7 + 0.3 * float(e + 1) / estagios)
	var h := tamanho.y * (0.7 + 0.3 * float(e + 1) / estagios)
	var parede := Color("8a7a62")
	var telhado := cor_telhado
	if bloqueado:
		parede = parede.darkened(0.55)
		telhado = telhado.darkened(0.55)
	# Sombra no chão
	draw_rect(Rect2(-w * 0.5 + 6, -h * 0.5 + 10, w, h), Color(0, 0, 0, 0.25))
	# Paredes (frente) e telhado (vista de cima, três quartos)
	draw_rect(Rect2(-w * 0.5, -h * 0.1, w, h * 0.6), parede)
	draw_rect(Rect2(-w * 0.5, -h * 0.1, w, 3), parede.lightened(0.2))
	var topo := PackedVector2Array([Vector2(-w * 0.55, -h * 0.1), Vector2(w * 0.55, -h * 0.1),
		Vector2(w * 0.4, -h * 0.5), Vector2(-w * 0.4, -h * 0.5)])
	draw_colored_polygon(topo, telhado)
	draw_line(Vector2(-w * 0.4, -h * 0.5), Vector2(w * 0.4, -h * 0.5), telhado.lightened(0.25), 2)
	# Porta
	draw_rect(Rect2(-6, h * 0.2, 12, h * 0.3), parede.darkened(0.5))
	# Estágios: janelas, segundo andar, torre, bandeira
	for i in mini(e + 1, 4):
		var x := -w * 0.4 + i * w * 0.22
		if absf(x) > 10:
			draw_rect(Rect2(x, h * 0.05, 6, 6), Color(0.95, 0.8, 0.45) if not bloqueado else parede.darkened(0.4))
	if e >= 2:
		draw_rect(Rect2(w * 0.25, -h * 0.75, w * 0.18, h * 0.35), parede.darkened(0.1))
		draw_colored_polygon(PackedVector2Array([Vector2(w * 0.22, -h * 0.75), Vector2(w * 0.46, -h * 0.75), Vector2(w * 0.34, -h * 0.95)]), telhado)
	if e >= 3:
		draw_line(Vector2(-w * 0.3, -h * 0.5), Vector2(-w * 0.3, -h * 0.95), Color(0.3, 0.2, 0.12), 2)
		draw_rect(Rect2(-w * 0.3, -h * 0.95, 14, 9), telhado.lightened(0.15))

## Fumaça da chaminé: bolinhas claras que sobem, crescem e somem.
class Fumaca:
	static var _bola: ImageTexture

	static func criar(cfg: Dictionary, fator: float) -> CPUParticles2D:
		if _bola == null:
			var img := Image.create_empty(7, 7, false, Image.FORMAT_RGBA8)
			for y in 7:
				for x in 7:
					if Vector2(x - 3, y - 3).length() < 3.4:
						img.set_pixel(x, y, Color(1, 1, 1) if x + y < 7 else Color(0.86, 0.86, 0.92))
			_bola = ImageTexture.create_from_image(img)
		var f := CPUParticles2D.new()
		f.name = "Fumaca"
		f.texture = _bola
		f.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		f.amount = maxi(1, roundi(int(cfg["particulas"]) * fator))
		f.lifetime = float(cfg["vida_s"])
		f.preprocess = f.lifetime
		f.direction = Vector2(0.25, -1)
		f.spread = 9.0
		f.gravity = Vector2(3, -2)
		f.initial_velocity_min = 9.0
		f.initial_velocity_max = 13.0
		var cresce := Curve.new()
		cresce.max_value = 2.0
		cresce.add_point(Vector2(0, 0.5))
		cresce.add_point(Vector2(1, 1.7))
		f.scale_amount_curve = cresce
		var cor := Gradient.new()
		cor.set_color(0, Color(0.95, 0.94, 0.98, 0.75))
		cor.set_color(1, Color(0.95, 0.94, 0.98, 0.0))
		f.color_ramp = cor
		f.z_index = 6
		return f
