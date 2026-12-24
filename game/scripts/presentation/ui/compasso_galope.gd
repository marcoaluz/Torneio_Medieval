class_name CompassoGalope
extends Control
## Compasso do galope, no canto do polegar: um anel fecha sobre a ferradura e
## encosta no aro na hora exata de tocar. O aro engrossa conforme a janela de
## acerto (Temperamento do cavalo). Cada toque acende a cor do resultado, com a
## palavra e a sequência de acertos em cima. Só mostra: lê o Galope da Justa.
## O aro de fora é a firmeza na sela: enche com o ritmo da passada e fica
## dourado a partir da marca (impacto.json > derrubada.firmeza), onde o compasso
## passa a segurar o cavaleiro no choque.
## Não recebe toques (o toque vale na tela inteira).

const COR_ACERTO := Color("ffd86b")
const COR_ERRO := Color("e8553d")
const COR_PERDIDO := Color("9a8b7a")
const RAIO_ALVO := 26.0
const RAIO_LONGE := 46.0
const DURACAO_TEXTO := 0.7

var sequencia := 0
var _fase := 0.0  ## 0 = acabou de bater, 1 = próxima batida
var _janela := 0.1  ## janela de acerto em fração do compasso
var _na_janela := false
var _ritmo := 0.0  ## acertos / batidas da passada
var _marca := 0.0  ## ritmo que deixa firme (0 = sem firmeza nos dados)
var _flash := 0.0
var _cor_flash := COR_ACERTO
var _texto: Label
var _tempo_texto := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(100, 100)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_texto = Ui.rotulo("", "Destaque", false)
	_texto.name = "Texto"
	_texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texto.add_theme_font_size_override("font_size", 26)
	_texto.add_theme_constant_override("outline_size", 8)
	_texto.add_theme_color_override("font_outline_color", Color("160c0b"))
	_texto.position = Vector2(0, -34)
	add_child(_texto)

func comecar() -> void:
	sequencia = 0
	_flash = 0.0
	_ritmo = 0.0
	_texto.text = ""

## Lê o relógio do galope do jogador.
func acompanhar(g: Galope, marca := 0.0) -> void:
	_marca = marca
	_ritmo = g.ritmo_milesimos() / 1000.0
	var p := g.compasso_ms()
	_fase = float(g.t_ms % p) / p
	_janela = clampf(float(g.janela_ms) / p, 0.02, 0.45)
	_na_janela = g.t_ms >= p / 2 and (_fase <= _janela or _fase >= 1.0 - _janela)
	queue_redraw()

## Resultado de um toque ("no_tempo", "fora_do_tempo", "rapido_demais",
## "perdido"); `desvio_ms` < 0 = tocou antes da batida.
func mostrar(resultado: String, desvio_ms: int) -> void:
	var chave := ""
	match resultado:
		"no_tempo":
			sequencia += 1
			_cor_flash = COR_ACERTO
			chave = "COMPASSO_NO_TEMPO"
		"perdido":
			sequencia = 0
			_cor_flash = COR_PERDIDO
			chave = "COMPASSO_PERDIDO"
		_:
			sequencia = 0
			_cor_flash = COR_ERRO
			chave = "COMPASSO_CEDO" if resultado == "rapido_demais" or desvio_ms < 0 else "COMPASSO_TARDE"
	_flash = 1.0
	_tempo_texto = DURACAO_TEXTO
	_texto.text = tr(chave) + (" ×%d" % sequencia if sequencia > 1 else "")
	_texto.add_theme_color_override("font_color", _cor_flash)
	_texto.modulate.a = 1.0

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta / 0.25, 0.0)
		queue_redraw()
	if _tempo_texto > 0.0:
		_tempo_texto -= delta
		_texto.modulate.a = clampf(_tempo_texto / 0.25, 0.0, 1.0)
	# No modo canhoto o canto é o direito: o texto cresce para dentro da tela.
	_texto.position.x = size.x - _texto.size.x if anchor_left > 0.5 else 0.0

func _draw() -> void:
	var c := size * 0.5
	draw_circle(c, 48.0, Color("160c0b", 0.72))
	draw_arc(c, 48.0, 0.0, TAU, 40, Color("8a6040"), 3.0)
	if _marca > 0.0:
		var topo := -PI * 0.5
		if _ritmo > 0.0:
			draw_arc(c, 48.0, topo, topo + TAU * minf(_ritmo, 0.999), 40, COR_ACERTO if _ritmo >= _marca else COR_ERRO, 6.0)
		var m := Vector2.from_angle(topo + TAU * _marca)
		draw_line(c + m * 42.0, c + m * 53.0, Color("fff4d8"), 4.0)
	# Aro do alvo: a grossura é a janela de acerto.
	var gr := maxf(5.0, (RAIO_LONGE - RAIO_ALVO) * _janela * 2.0)
	draw_arc(c, RAIO_ALVO, 0.0, TAU, 36, Color(COR_ACERTO, 0.95 if _na_janela else 0.35), gr)
	# Anel que fecha.
	var r := lerpf(RAIO_LONGE, RAIO_ALVO, _fase)
	draw_arc(c, r, 0.0, TAU, 40, Color("fff4d8"), 3.0)
	# Ferradura.
	var tam := 1.15 if _na_janela else 1.0
	draw_set_transform(c, 0.0, Vector2(tam, tam))
	draw_arc(Vector2(0, -1), 11.0, deg_to_rad(130), deg_to_rad(410), 20, Color("160c0b"), 10.0)
	draw_arc(Vector2(0, -1), 11.0, deg_to_rad(135), deg_to_rad(405), 20, Color("d3c8ba"), 6.0)
	draw_set_transform(Vector2.ZERO)
	if _flash > 0.0:
		draw_circle(c, 46.0, Color(_cor_flash, _flash * 0.45))
