@tool
class_name Cavaleiro
extends Node2D
## Cavaleiro montado da justa (apresentação). A origem é o chão entre as patas
## do cavalo; a arte é desenhada olhando para a direita, num quadro de 160×160.
##
## Encaixes das camadas (montadas pelo nó Camadas, CamadasPersonagem, a
## partir de game/data/personagem/camadas.json):
##   Visual/Cavalo, Visual/Cavalo/Manta, Visual/Cavaleiro/Corpo,
##   Visual/Cavaleiro/Peito, Visual/Cavaleiro/Capacete,
##   Visual/Cavaleiro/Escudo, Visual/Lanca.
## Capacete, Peito e Escudo também são os alvos da mira (pontuação do GDD).
## O espelhamento e a escala ficam em Visual; o Brasao desfaz o espelhamento
## para o símbolo nunca sair invertido (GDD: brasão aplicado depois do espelho).

const COR_REALCE := Color(1.35, 1.3, 1.15)
const COR_REALCE_FALTA := Color(1.3, 0.85, 0.8)

## 1 = corre para a direita (jogador), -1 = para a esquerda (rival).
@export_enum("Esquerda:-1", "Direita:1") var direcao := 1:
	set(v):
		direcao = v
		_aplicar_orientacao()
## Escala do desenho; o rival usa um pouco menos de 1 (está mais longe).
@export_range(0.5, 1.5, 0.05) var escala := 1.0:
	set(v):
		escala = v
		_aplicar_orientacao()
## Cores da casa (nomes de game/data/personagem/paletas.json), aplicadas
## pelo shader de paleta em todas as camadas.
@export var casa_principal := "azul_real"
@export var casa_secundaria := "ouro_velho"
@export var casa_metal := "ferro"
## Cor principal da casa (para a interface, como o retrato da plaquinha).
var cor_casa: Color:
	get:
		var pal: Variant = Balanceamento.ler_json(CamadasPersonagem.PALETAS)
		if pal is Dictionary and pal["cores_casa"].has(casa_principal):
			return Color(pal["cores_casa"][casa_principal])
		return Color.GRAY

var caido := false
var _posicao_lanca := Vector2.ZERO
var _posicao_escudo := Vector2.ZERO
var _tween_guarda: Tween
var _tween_queda: Tween
var _no_chao := {}  ## nó caído -> posição no mundo

## Gesto do golpe (só apresentação): -1 = recolhido (preparando), 0 = em
## guarda, 1 = estocada. O tronco (Visual/Cavaleiro) gira em torno da sela e a
## lança avança junto, para o golpe se ler mesmo parado no hit-stop. Na
## estocada o cavaleiro se ergue um pouco nos estribos; no contato a lança
## treme (tremor, que some sozinho) e o tranco empurra o tronco de volta.
const PIVO_SELA := Vector2(2, -80)
const GESTO_INCLINACAO_GRAUS := 11.0
const GESTO_ESTOCADA_PX := 3.0  ## mais que isso solta a guarda da mão desenhada
const GESTO_RECUO_PX := 3.0
const GESTO_ERGUE_PX := 2.0  ## de pé nos estribos, na estocada
const TREMOR_GRAUS := 3.0
const TREMOR_CICLOS := 5.0
var _tremor := 0.0  ## 1 = acabou de bater, 0 = parado
var _tremor_fase := 0.0
var gesto := 0.0:
	set(v):
		gesto = v
		_aplicar_gesto()
var _tween_gesto: Tween
## Ângulo da lança apontada para o adversário (radianos, no quadro do Visual,
## olhando à direita), somado ao do gesto. Limitado a LANCA_MAX_GRAUS.
const LANCA_MAX_GRAUS := 28.0
var mira_lanca := 0.0:
	set(v):
		mira_lanca = clampf(v, -deg_to_rad(LANCA_MAX_GRAUS), deg_to_rad(LANCA_MAX_GRAUS))
		_aplicar_gesto()

## Ângulo (no quadro do Visual) para a lança, saindo da mão, apontar a `alvo`.
func angulo_para(alvo: Vector2) -> float:
	var v := visual()
	if v == null:
		return 0.0
	var d := v.to_local(alvo) - _posicao_lanca
	return atan2(d.y, d.x)

func _ready() -> void:
	process_priority = 10  # depois do controlador mover o cavalo
	set_process(false)
	_aplicar_orientacao()
	if not Engine.is_editor_hint():
		definir_casa({"principal": casa_principal, "secundaria": casa_secundaria, "metal": casa_metal})
		definir_brasao({"cor1": casa_principal, "cor2": casa_secundaria, "cor_simbolo": casa_secundaria})
	var lanca := get_node_or_null("Visual/Lanca") as Node2D
	if lanca:
		_posicao_lanca = lanca.position
	var escudo := get_node_or_null("Visual/Cavaleiro/Escudo") as Node2D
	if escudo:
		_posicao_escudo = escudo.position

func camadas() -> CamadasPersonagem:
	return get_node_or_null("Camadas") as CamadasPersonagem

## Cores da casa ({principal, secundaria, metal, ...}, nomes de paletas.json).
func definir_casa(casa: Dictionary) -> void:
	var c := camadas()
	if c:
		var atual := {"principal": casa_principal, "secundaria": casa_secundaria, "metal": casa_metal}
		atual.merge(casa, true)
		casa_principal = atual["principal"]
		casa_secundaria = atual["secundaria"]
		casa_metal = atual["metal"]
		c.definir_casa(atual)

## Animação das camadas ("parado", "galope") e o quanto ela corre.
func animar(nome: String, velocidade := 1.0) -> void:
	var c := camadas()
	if c:
		c.tocar(nome)
		c.velocidade = velocidade

func visual() -> Node2D:
	return get_node_or_null("Visual")

func brasao() -> Node2D:
	return get_node_or_null("Visual/Cavaleiro/Escudo/Brasao")

## Tamanho (px) do brasão em cada lugar onde aparece.
const LUGARES_BRASAO := {
	"Visual/Cavaleiro/Escudo/Brasao": Vector2i(12, 16),
	"Visual/Cavaleiro/Peito/BrasaoPeito": Vector2i(10, 12),
	"Visual/Cavalo/Manta/BrasaoManta": Vector2i(14, 16),
}

## Brasão da casa ({forma, divisao, cor1, cor2, simbolo, posicao, cor_simbolo})
## no escudo, na sobreveste e na caparação.
func definir_brasao(dados: Dictionary) -> void:
	for caminho: String in LUGARES_BRASAO:
		var img := get_node_or_null(caminho + "/Imagem") as Sprite2D
		if img:
			img.texture = GeradorBrasao.textura(dados, LUGARES_BRASAO[caminho])

## Textura do brasão do escudo (para a plaquinha da interface).
func brasao_textura() -> Texture2D:
	var img := get_node_or_null("Visual/Cavaleiro/Escudo/Brasao/Imagem") as Sprite2D
	return img.texture if img else null

## Centro do quadro de 160×160 (cavalo e cavaleiro), já com a escala.
func centro() -> Vector2:
	return global_position + Vector2(0, -80 * escala)

## Brilho leve na zona sob a ponta da lança: "capacete", "peito", "escudo",
## "cavalo" (falta, puxa para o vermelho) ou "" para apagar.
## Sinal no próprio cavaleiro, sem círculo na tela (GDD).
func realcar(zona: String) -> void:
	var nos := {"capacete": "Visual/Cavaleiro/Capacete", "peito": "Visual/Cavaleiro/Peito",
		"escudo": "Visual/Cavaleiro/Escudo", "cavalo": "Visual/Cavalo"}
	for z: String in nos:
		var no := get_node_or_null(nos[z]) as CanvasItem
		if no == null:
			continue
		if z != zona:
			no.modulate = Color.WHITE
		elif z == "cavalo":
			no.modulate = COR_REALCE_FALTA
		else:
			no.modulate = COR_REALCE

## Recolhe o tronco e puxa a lança (o golpe vem a seguir): puxa fundo e
## assenta um pouco, firmando a lança debaixo do braço.
func preparar_golpe(duracao := 0.18) -> void:
	if caido:
		return
	var t := _novo_tween_gesto()
	t.tween_property(self, "gesto", -0.8, duracao * 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "gesto", -0.65, duracao * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Estocada em quatro tempos: antecipação curta (recolhe mais um pouco),
## estocada com sobra, tranco do contato (a lança treme e o tronco volta um
## pouco) e, depois de segurar, a volta à guarda. A ponta chega ao fim em
## `ida` + antecipação, que o controlador casa com o choque.
func golpear(ida := 0.06, segura := 0.6, volta := 0.5) -> void:
	if caido:
		return
	var t := _novo_tween_gesto()
	t.tween_property(self, "gesto", minf(gesto, 0.0) - 0.2, 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "gesto", 1.0, ida).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_callback(tremer)
	t.tween_property(self, "gesto", 0.78, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.tween_property(self, "gesto", 0.92, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_interval(maxf(segura - 0.25, 0.0))
	t.tween_property(self, "gesto", 0.0, volta).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

## Guarda: leva o escudo (com o brasão) para `desloc` px do lugar dele, no
## quadro do cavaleiro (mira.json > guardas: o mesmo tanto que a regra move a
## zona). Vector2.ZERO baixa.
func erguer_escudo(desloc: Vector2, duracao := 0.2) -> void:
	if caido:
		return
	if _tween_guarda and _tween_guarda.is_valid():
		_tween_guarda.kill()
	_tween_guarda = create_tween()
	_tween_guarda.tween_method(_mover_escudo, _deslocamento_escudo(), desloc, duracao) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _deslocamento_escudo() -> Vector2:
	var escudo := get_node_or_null("Visual/Cavaleiro/Escudo") as Node2D
	return escudo.position - _posicao_escudo if escudo else Vector2.ZERO

func _mover_escudo(desloc: Vector2) -> void:
	var escudo := get_node_or_null("Visual/Cavaleiro/Escudo") as Node2D
	if escudo:
		escudo.position = _posicao_escudo + desloc

## Lança treme no contato e para sozinha (vale também para o rival).
func tremer(duracao := 0.45) -> void:
	if caido:
		return
	create_tween().tween_method(_passo_tremor, 0.0, 1.0, duracao)

func _passo_tremor(p: float) -> void:
	_tremor = (1.0 - p) * (1.0 - p)
	_tremor_fase = p * TAU * TREMOR_CICLOS
	_aplicar_gesto()

func _novo_tween_gesto() -> Tween:
	if _tween_gesto and _tween_gesto.is_valid():
		_tween_gesto.kill()
	_tween_gesto = create_tween()
	return _tween_gesto

func _aplicar_gesto() -> void:
	if caido:
		return
	var corpo := get_node_or_null("Visual/Cavaleiro") as Node2D
	var lanca := get_node_or_null("Visual/Lanca") as Node2D
	if corpo == null:
		return
	var a := deg_to_rad(GESTO_INCLINACAO_GRAUS) * gesto
	# Gira em torno da sela: posição = pivô + (origem - pivô) girada.
	var ergue := Vector2(0.0, -GESTO_ERGUE_PX * maxf(gesto, 0.0))
	corpo.rotation = a
	corpo.position = PIVO_SELA - PIVO_SELA.rotated(a) + ergue
	if lanca:
		var avanco := gesto * (GESTO_ESTOCADA_PX if gesto > 0.0 else GESTO_RECUO_PX)
		var treme := deg_to_rad(TREMOR_GRAUS) * _tremor * sin(_tremor_fase)
		lanca.rotation = a * 0.35 + mira_lanca + treme  # a ponta continua mirando o rival
		lanca.position = PIVO_SELA + (_posicao_lanca - PIVO_SELA).rotated(a) + Vector2(avanco, 0) + ergue

## Derrubada: o cavaleiro (Visual/Cavaleiro) cai para trás, saindo do cavalo, e
## a lança escapa da mão e fica no chão, em `lanca_pos`. `giro_graus` e
## `distancia` em px do quadro. No chão, os dois ficam onde caíram: o cavalo
## segue sem eles.
func cair(duracao: float, giro_graus: float, distancia: float, lanca_giro := 353.0, lanca_pos := Vector2(-26, 0)) -> void:
	var corpo := get_node_or_null("Visual/Cavaleiro") as Node2D
	var lanca := get_node_or_null("Visual/Lanca") as Node2D
	if corpo == null:
		return
	if _tween_gesto and _tween_gesto.is_valid():
		_tween_gesto.kill()
	caido = true
	var t := create_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(corpo, "rotation_degrees", -giro_graus, duracao)
	t.tween_property(corpo, "position", Vector2(-distancia, distancia * 0.6), duracao)
	if lanca:
		t.tween_property(lanca, "rotation_degrees", -lanca_giro, duracao)
		t.tween_property(lanca, "position:x", lanca_pos.x, duracao).set_trans(Tween.TRANS_LINEAR)
		t.tween_property(lanca, "position:y", lanca_pos.y, duracao)
	_tween_queda = t
	t.chain().tween_callback(func():
		for no: Node2D in [corpo, lanca]:
			if no:
				_no_chao[no] = no.global_position
		set_process(true))

func _process(_delta: float) -> void:
	for no: Node2D in _no_chao:
		no.global_position = _no_chao[no]

## A lança estilhaça no contato: fica curta até a próxima passada.
func quebrar_lanca(escala: float) -> void:
	var lanca := get_node_or_null("Visual/Lanca") as Node2D
	if lanca:
		lanca.scale.x = escala

## Volta tudo ao normal (começo de passada).
func restaurar() -> void:
	if _tween_gesto and _tween_gesto.is_valid():
		_tween_gesto.kill()
	if _tween_guarda and _tween_guarda.is_valid():
		_tween_guarda.kill()
	if _tween_queda and _tween_queda.is_valid():
		_tween_queda.kill()
	_no_chao.clear()
	set_process(false)
	caido = false
	_tremor = 0.0
	_mover_escudo(Vector2.ZERO)
	mira_lanca = 0.0
	gesto = 0.0
	var corpo := get_node_or_null("Visual/Cavaleiro") as Node2D
	if corpo:
		corpo.rotation = 0.0
		corpo.position = Vector2.ZERO
	var lanca := get_node_or_null("Visual/Lanca") as Node2D
	if lanca:
		lanca.rotation = 0.0
		lanca.scale = Vector2.ONE
		lanca.position = _posicao_lanca
	realcar("")

## Nó que representa uma zona do alvo: "capacete", "peito", "escudo" ou "cavalo".
func no_da_zona(zona: String) -> Node2D:
	match zona:
		"capacete": return get_node_or_null("Visual/Cavaleiro/Capacete")
		"peito": return get_node_or_null("Visual/Cavaleiro/Peito")
		"escudo": return get_node_or_null("Visual/Cavaleiro/Escudo")
		"cavalo": return get_node_or_null("Visual/Cavalo/Manta")
	return null

## Posição global de um alvo da mira: "Capacete", "Peito" ou "Escudo".
func ponto_alvo(nome: String) -> Vector2:
	var no := get_node("Visual/Cavaleiro/" + nome) as Node2D
	return no.global_position

func _aplicar_orientacao() -> void:
	var v := visual()
	if v == null:
		return
	v.scale = Vector2(direcao * escala, escala)
	# Os brasões desfazem o espelho (nunca saem invertidos).
	for caminho: String in LUGARES_BRASAO:
		var b := get_node_or_null(caminho) as Node2D
		if b != null:
			b.scale.x = direcao

