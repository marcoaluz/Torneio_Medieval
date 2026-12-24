class_name VidaVila
extends Node2D
## Vila viva (Pacote 2.6, GDD Vila viva): o que acontece em cada prédio,
## conforme ele está ocupado (timer do Jogador em andamento) ou ocioso.
##   Campo de treino: o cavaleiro do jogador, com a armadura atual, galopando
##     contra o estafermo (ocupado) ou a pé, parado ao lado (ocioso).
##   Estábulo: o cavalo do jogador escovado pelo cavalariço / comendo feno,
##     alternando; deitado quando cansado.
##   Armeiro e ferreiro: martelando com faíscas (ocupado) ou parados.
##   Casa senhorial: a bandeira com o brasão da casa no alto e, se o jogador
##     tem ordem, a bandeira da ordem no outro mastro (3.20).
##   Praça: até `praca_max` cavaleiros da ordem (simulados) passando a cavalo.
##   Arena: o arauto parado.
##   Tochas em frente aos prédios (AmbienteVila acende à noite).
## Os objetos (estafermo, bigorna, feno, mastro) vêm de
## game/art/sprites/vila/objetos/, desenhados por tools/desenhar_mapa.py.

const CAVALEIRO := preload("res://game/scenes/arena/cavaleiro.tscn")
const FAISCAS := preload("res://game/scenes/arena/efeitos/faiscas.tscn")

var vila: Vila
var _jog: ServicoJogador
var _cfg: Dictionary
var _t := 0.0
var _proxima_martelada := 0.0

## Elementos criados (os testes olham estes).
var cavaleiro_treino: Cavaleiro
var cavaleiro_a_pe: CamadasPersonagem
var estafermo: Estafermo
var cavalo: CamadasPersonagem
var cavalarico: CamadasPersonagem
var feno: Node2D
var armeiro: CamadasPersonagem
var ferreira: CamadasPersonagem
var mestre_armas: CamadasPersonagem
var arauto: CamadasPersonagem
var bandeira: Sprite2D
var bandeira_ordem: Sprite2D
var mastro_ordem: Node2D
var cavaleiros_ordem: Array[Cavaleiro] = []
var estado_estabulo := "escovado"

func configurar(v: Vila, jog: ServicoJogador) -> void:
	vila = v
	_jog = jog
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(AmbienteVila.DADOS))["vida"]
	_montar()
	atualizar()

func _montar() -> void:
	var p := func(nome: String) -> Vector2: return vila.predios[nome].position
	# Campo de treino
	var ct: Vector2 = p.call("campo_treino")
	estafermo = Estafermo.new()
	estafermo.position = ct + Vector2(6, 44)
	add_child(estafermo)
	cavaleiro_treino = CAVALEIRO.instantiate()
	cavaleiro_treino.scale = Vector2(0.3, 0.3)
	cavaleiro_treino.position = ct + Vector2(-44, 44)
	add_child(cavaleiro_treino)
	cavaleiro_a_pe = _figura(ct + Vector2(-22, 38), {})
	mestre_armas = _figura(ct + Vector2(36, 34), {"principal": "verde_floresta", "secundaria": "preto_carvao", "pele": "morena", "cabelo": "grisalho"}, {"peitoral": "couro_batido"})
	# Estábulo
	var es: Vector2 = p.call("estabulo")
	cavalo = CamadasPersonagem.new()
	cavalo.tamanho = "justa"
	cavalo.scale = Vector2(0.3, 0.3)
	cavalo.position = es + Vector2(-20, 44)
	add_child(cavalo)
	feno = Feno.new()
	feno.position = es + Vector2(8, 44)
	add_child(feno)
	cavalarico = _figura(es + Vector2(6, 44), {"principal": "ouro_velho", "secundaria": "ouro_velho", "pele": "clara", "cabelo": "ruivo"}, {"peitoral": "cota_simples"})
	# Armeiro e ferreiro
	armeiro = _figura(p.call("armeiro") + Vector2(-84, 38), {"principal": "azul_real", "secundaria": "prata", "pele": "escura", "cabelo": "preto"}, {"peitoral": "brigantina"})
	ferreira = _figura(p.call("ferreiro") + Vector2(-54, 46), {"principal": "vermelho_sangue", "secundaria": "preto_carvao", "pele": "media", "cabelo": "castanho"}, {"peitoral": "couro_batido", "corpo": "feminino", "cabelo": "2"})
	var bigorna := Bigorna.new()
	bigorna.position = p.call("armeiro") + Vector2(-68, 40)
	add_child(bigorna)
	# Arena e casa senhorial
	arauto = _figura(p.call("arena") + Vector2(-106, 34), {"principal": "ouro_velho", "secundaria": "vermelho_sangue", "pele": "clara", "cabelo": "loiro"}, {"peitoral": "guarda_real"})
	var cs: Vector2 = p.call("casa_senhorial")
	var mastro := Mastro.new()
	mastro.position = cs + Vector2(62, 44)
	add_child(mastro)
	bandeira = Sprite2D.new()
	bandeira.centered = false
	bandeira.position = mastro.position + Vector2(1, -66)
	add_child(bandeira)
	mastro_ordem = Mastro.new()
	mastro_ordem.position = cs + Vector2(-62, 44)
	add_child(mastro_ordem)
	bandeira_ordem = Sprite2D.new()
	bandeira_ordem.centered = false
	bandeira_ordem.position = mastro_ordem.position + Vector2(1, -66)
	add_child(bandeira_ordem)
	# Tochas em frente aos prédios
	for nome: String in vila.predios:
		var t := Tocha.new()
		t.position = vila.predios[nome].position + Vector2(vila.predios[nome].tamanho.x * 0.5 + 2, 44)
		add_child(t)

## Figura a pé (camadas da vila); com `roupa`, é um aldeão: sem elmo nem escudo
## e cada um com a sua roupa, pele e cabelo.
func _figura(pos: Vector2, casa: Dictionary, roupa := {}) -> CamadasPersonagem:
	var f := CamadasPersonagem.new()
	f.tamanho = "vila"
	f.position = pos
	f.scale = Vector2.ONE * float(_cfg["figura_escala"])
	add_child(f)
	if not roupa.is_empty():
		f.definir_casa(casa)
		var pecas := {"elmo": "nenhum", "escudo": "nenhum"}
		pecas.merge(roupa)
		f.vestir(pecas)
	return f

## Recalcula quem aparece e o que faz, pelos dados do jogador.
func atualizar() -> void:
	var treinando := ocupado("campo_treino")
	AparenciaJogador.vestir_cavaleiro(cavaleiro_treino, _jog)
	AparenciaJogador.vestir_camadas(cavaleiro_a_pe, _jog)
	cavaleiro_treino.visible = treinando
	cavaleiro_a_pe.visible = not treinando
	mestre_armas.visible = not treinando
	if treinando:
		cavaleiro_treino.animar("galope")
	# Estábulo
	var pecas_cavalo := {"pelagem": _jog.cavalo_ativo().get("pelagem", "alazao")}
	for k in ["caparacao", "corpo", "rosto", "cabelo", "pernas", "peitoral", "sobreveste", "elmo", "cimeira", "escudo", "lanca"]:
		pecas_cavalo[k] = "nenhum"
	cavalo.vestir(pecas_cavalo)
	var cansado := _jog.cavalo_cansado()
	estado_estabulo = "deitado" if cansado else ("escovado" if int(_t / float(_cfg["estabulo_troca_s"])) % 2 == 0 else "comendo")
	cavalo.rotation_degrees = 0.0
	cavalo.scale = Vector2(0.3, 0.3) if not cansado else Vector2(0.3, 0.2)
	cavalarico.visible = estado_estabulo == "escovado"
	feno.visible = estado_estabulo == "comendo"
	# Bandeira da casa
	bandeira.texture = GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(14, 20), false)
	# Bandeira da ordem e cavaleiros dela na praça
	var tem_ordem := _jog.tem_ordem()
	mastro_ordem.visible = tem_ordem
	bandeira_ordem.visible = tem_ordem
	if tem_ordem:
		bandeira_ordem.texture = GeradorBrasao.textura(_jog.brasao_da_ordem(), Vector2i(14, 20), false)
	_atualizar_cavaleiros_ordem()

## Cria ou refaz os cavaleiros da ordem na praça quando a lista muda.
func _atualizar_cavaleiros_ordem() -> void:
	var lista := _jog.cavaleiros_da_ordem()
	var ids: Array = lista.map(func(c): return c["id"])
	var atuais: Array = cavaleiros_ordem.map(func(c): return c.get_meta("membro_id"))
	if ids == atuais:
		return
	for c in cavaleiros_ordem:
		c.queue_free()
	cavaleiros_ordem.clear()
	for i in lista.size():
		var d: Dictionary = lista[i]
		var cav: Cavaleiro = CAVALEIRO.instantiate()
		cav.scale = Vector2.ONE * float(_cfg.get("praca_escala", 0.3))
		cav.set_meta("membro_id", d["id"])
		cav.set_meta("fase", float(i) / float(maxi(lista.size(), 1)))
		add_child(cav)
		cav.definir_casa(d["casa"])
		var pecas := _jog.visual_das_pecas()
		pecas["pelagem"] = d["pelagem"]
		pecas["corpo"] = d["corpo"]
		cav.camadas().vestir(pecas)
		cav.definir_brasao(d["brasao"])
		cav.animar("galope")
		cavaleiros_ordem.append(cav)

func ocupado(nome: String) -> bool:
	var t := _jog.timer_do_predio(nome)
	return not t.is_empty() and not ServicoTempo.pronto(int(t["termina_em"]))

func _process(delta: float) -> void:
	_t += delta
	if cavaleiro_treino and cavaleiro_treino.visible:
		# Ida e volta passando pelo estafermo; o braço gira na passada.
		var volta := float(_cfg["treino_volta_s"])
		var fase := fmod(_t, volta) / volta
		var ida := fase < 0.5
		var k := fase * 2.0 if ida else (1.0 - fase) * 2.0
		var ct: Vector2 = vila.predios["campo_treino"].position
		cavaleiro_treino.position = ct + Vector2(lerpf(-52, 58, k), 46)
		cavaleiro_treino.direcao = 1 if ida else -1
		if absf(k - 0.5) < 0.03:
			estafermo.girar()
	# Cavaleiros da ordem: ida e volta pela praça, cada um com seu passo.
	for i in cavaleiros_ordem.size():
		var cav := cavaleiros_ordem[i]
		var periodo := float(_cfg.get("praca_volta_s", 16.0)) + 3.0 * i
		var fase := fmod(_t / periodo + float(cav.get_meta("fase")), 1.0)
		var ida := fase < 0.5
		var k := fase * 2.0 if ida else (1.0 - fase) * 2.0
		cav.position = Vector2(lerpf(float(_cfg["praca_x"][0]), float(_cfg["praca_x"][1]), k), float(_cfg.get("praca_y", 336.0)) + 4.0 * i)
		cav.direcao = 1 if ida else -1
	var es_antes := estado_estabulo
	if not _jog.cavalo_cansado():
		estado_estabulo = "escovado" if int(_t / float(_cfg["estabulo_troca_s"])) % 2 == 0 else "comendo"
		if es_antes != estado_estabulo:
			cavalarico.visible = estado_estabulo == "escovado"
			feno.visible = estado_estabulo == "comendo"
	if cavalarico and cavalarico.visible:
		cavalarico.position.y = vila.predios["estabulo"].position.y + 44 + sin(_t * 6.0) * 1.0
	_martelar(delta)

## Armeiro e ferreiro martelam (faíscas) quando o prédio está ocupado.
func _martelar(delta: float) -> void:
	_proxima_martelada -= delta
	if _proxima_martelada > 0.0:
		return
	_proxima_martelada = float(_cfg["martelo_s"])
	for par: Array in [["armeiro", armeiro], ["ferreiro", ferreira]]:
		var npc: CamadasPersonagem = par[1]
		if ocupado(par[0]):
			npc.tocar("andar")
			var f := FAISCAS.instantiate() as CPUParticles2D
			f.amount = 6
			f.direction = Vector2(0, -1)
			add_child(f)
			f.global_position = npc.global_position + Vector2(14, -6)
			f.emitting = true
			f.finished.connect(f.queue_free)
		else:
			npc.tocar("parado")

## Objeto parado: o desenho com o pé em (0, 0).
class Objeto extends Sprite2D:
	const PASTA := "res://game/art/sprites/vila/objetos/"
	var pe := Vector2.ZERO

	func _init(arquivo: String, pe_no_quadro: Vector2) -> void:
		texture = load(PASTA + arquivo + ".png")
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		centered = false
		pe = pe_no_quadro
		offset = -pe

## Estafermo: o braço com o escudo e o saco gira quando a lança acerta (8 quadros).
class Estafermo extends Objeto:
	const QUADROS := 8
	var angulo := 0.0
	var _vel := 0.0

	func _init() -> void:
		super("estafermo", Vector2(32, 62))
		hframes = QUADROS

	func girar() -> void:
		_vel = 14.0

	func _process(delta: float) -> void:
		if _vel > 0.0:
			angulo += _vel * delta
			_vel = maxf(_vel - 10.0 * delta, 0.0)
			frame = posmod(roundi(angulo / TAU * QUADROS), QUADROS)

class Feno extends Objeto:
	func _init() -> void:
		super("feno", Vector2(20, 24))

class Bigorna extends Objeto:
	func _init() -> void:
		super("bigorna", Vector2(16, 26))

class Mastro extends Objeto:
	func _init() -> void:
		super("mastro", Vector2(7, 80))
