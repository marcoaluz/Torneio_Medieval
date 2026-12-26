class_name InterfaceJusta
extends Control
## Interface da justa (Pacote 1.7): plaquinhas no topo (jogador à esquerda,
## rival à direita), placar e "Passada 1/3" no centro, letreiro curto para
## (também o botão do escudo acima do da habilidade, na Corrida, e o aro do
## firmar na sela na Mira, depois de soltar a lança)
## largada/golpe/habilidade, barra de distância embaixo, compasso do galope no
## canto esquerdo, botão da habilidade no direito (trocam no modo canhoto) e o
## cartão do resultado no fim, com estrelas e prêmios.
## Só mostra: lê o estado da Justa e escuta os sinais do ControladorJusta.
## Textos sempre por tr() (game/i18n/textos.csv). Só o botão recebe toque.

@export var controlador: ControladorJusta
## Tempo do letreiro na tela (s).
@export var duracao_letreiro := 1.2
## Tempo do aviso da largada na tela (s): "Largada perfeita!", "Boa largada"
## ou "Largada ruim", com o motivo e o efeito (números dos dados).
@export var duracao_largada := 2.2
const COR_LARGADA := {"perfeita": Color(1.0, 0.84, 0.35), "boa": Color(0.92, 0.9, 0.84), "ruim": Color(0.95, 0.5, 0.42)}

@onready var plaquinha_jogador: Plaquinha = $Topo/PlaquinhaJogador
@onready var plaquinha_rival: Plaquinha = $Topo/PlaquinhaRival
@onready var placar: Label = $Topo/Centro/Placar
@onready var passada: Label = $Topo/Centro/Passada
@onready var letreiro: Label = $Letreiro
@onready var resultado: PanelContainer = $Resultado
@onready var resultado_titulo: Label = $Resultado/Coluna/Faixa/Titulo
@onready var resultado_motivo: Label = $Resultado/Coluna/Motivo
@onready var resultado_dica: Label = $Resultado/Coluna/Dica
@onready var _estrelas: HBoxContainer = $Resultado/Coluna/Estrelas
@onready var _premios: HFlowContainer = $Resultado/Coluna/Premios
@onready var barra: BarraDistancia = $BarraDistancia
@onready var compasso: CompassoGalope = $Compasso
@onready var _dica: Label = $Dica
@onready var botao: BotaoHabilidade = $BotaoHabilidade

var _armadura_inicial_jogador := 0
var _armadura_inicial_rival := 0
var _tempo_letreiro := 0.0
## Base do aviso da largada: acima da dica de duas linhas (nada se sobrepõe).
const BASE_AVISO_LARGADA := -134.0
var _tempo_largada := 0.0
var _aviso_largada: PanelContainer
var _largada_titulo: Label
var _largada_detalhe: Label
var _raios: RaiosLuz
## Botão do escudo (Corrida, acima do da habilidade) e aro do firmar (Mira).
var _botao_escudo: Button
var _aro: AroFirmar
var _avisou_cansada := false  ## letreiro "Mão cansada!" já saiu nesta Mira

func _ready() -> void:
	_vestir_arte()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in find_children("*", "Control", true, false):
		if c != botao:
			(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	letreiro.visible = false
	_criar_aviso_largada()
	_criar_botao_escudo()
	_criar_aro_firmar()
	resultado.visible = false
	botao.visible = false
	compasso.visible = false
	_dica.visible = false
	botao.pressed.connect(_ao_apertar_botao)
	# Modo canhoto (3.24): o botão da habilidade vai para a esquerda.
	var ac := get_node_or_null("/root/Acessibilidade") as OpcoesAcessibilidade
	if ac and ac.canhoto():
		for c: Control in [botao, _botao_escudo, compasso, barra, _dica]:
			OpcoesAcessibilidade.espelhar(c)
	if controlador:
		controlador.apresentacao_comecou.connect(_ao_comecar_passada)
		controlador.toque_galope.connect(func(res, desvio, _v, _f): compasso.mostrar(res, desvio))
		controlador.largada_avaliada.connect(_ao_avaliar_largada)
		controlador.habilidade_ativada.connect(_ao_ativar_habilidade)
		controlador.guarda_mostrada.connect(func(_p, g): if g != "": mostrar_letreiro(tr("GUARDA_" + g.to_upper())))
		controlador.rival_fintou.connect(func(_p, _z): mostrar_letreiro(tr("FINTA_RIVAL")))
		controlador.firmou_na_sela.connect(func(_p, q): mostrar_letreiro(tr("FIRMAR_" + q.to_upper())))
		controlador.impacto_resolvido.connect(_ao_resolver_impacto)
		controlador.justa_terminou.connect(_ao_terminar)
		controlador.fase_mudou.connect(_ao_mudar_fase)

## A interface ocupa este ponto da tela (para o jogo não tratar o toque)?
func contem_ponto(ponto_tela: Vector2) -> bool:
	for b: Control in [botao, _botao_escudo]:
		if b and b.visible and b.get_global_rect().has_point(ponto_tela):
			return true
	return false

func _process(delta: float) -> void:
	if _tempo_letreiro > 0.0:
		_tempo_letreiro -= delta
		if _tempo_letreiro <= 0.0:
			letreiro.visible = false
	if _tempo_largada > 0.0:
		_tempo_largada -= delta
		if _tempo_largada <= 0.3:
			_aviso_largada.modulate.a = clampf(_tempo_largada / 0.3, 0.0, 1.0)
		if _tempo_largada <= 0.0:
			_aviso_largada.visible = false
	var j := controlador.justa if controlador else null
	if j == null:
		return
	plaquinha_jogador.atualizar(_fracao_armadura(j.lado_jogador, _armadura_inicial_jogador),
		float(j.jogador.folego) / maxi(j.jogador.folego_max, 1))
	plaquinha_rival.atualizar(_fracao_armadura(j.lado_rival, _armadura_inicial_rival),
		float(j.rival.folego) / maxi(j.rival.folego_max, 1))
	placar.text = "%d  ×  %d" % [j.fases.placar_jogador, j.fases.placar_rival]
	var total := j.fases.total_passadas()
	if j.fases.passada > total:
		passada.text = tr("JUSTA_PASSADA_EXTRA")
	else:
		passada.text = tr("JUSTA_PASSADA").format({"atual": j.fases.passada, "total": total})
	_atualizar_botao(j)
	_atualizar_escudo(j)
	_atualizar_aro(j)
	_avisar_mao_cansada(j)
	compasso.visible = j.fases.fase == JustaFases.Fase.CORRIDA
	if compasso.visible:
		var firmeza: Dictionary = j.configuracao()["impacto"]["derrubada"].get("firmeza", {})
		compasso.acompanhar(j.jogador, float(firmeza.get("neutro_milesimos", 0)) / 1000.0)

func _atualizar_botao(j: Justa) -> void:
	var nome := j.habilidade_ativa_de(true)
	botao.visible = nome != "" and not j.terminou() and controlador.modo != "exibicao"
	if not botao.visible:
		return
	botao.text = tr("HABILIDADE_" + nome.to_upper())
	if j.habilidade_usada_jogador:
		botao.carga = 0.0
		botao.disabled = true
	else:
		botao.carga = j.carga_habilidade(true)
		botao.disabled = not (j.fases.fase == JustaFases.Fase.CORRIDA and j.habilidade_carregada(true))

## Botão do escudo: só na Corrida, se a mira tiver a guarda alta.
func _atualizar_escudo(j: Justa) -> void:
	_botao_escudo.visible = j.fases.fase == JustaFases.Fase.CORRIDA and controlador.modo != "exibicao" \
		and j.configuracao()["mira"].get("guardas", {}).has("alta")
	if _botao_escudo.visible:
		_botao_escudo.text = tr("GUARDA_BAIXAR" if j.guarda_jogador == "alta" else "GUARDA_ERGUER")

## Balanço: segurou além do limite, a mão cansa (um letreiro por Mira).
func _avisar_mao_cansada(j: Justa) -> void:
	if j.fases.fase != JustaFases.Fase.MIRA:
		_avisou_cansada = false
		return
	var b: Dictionary = j.configuracao()["mira"].get("balanco", {})
	if not _avisou_cansada and j.balanco_ativo and j.segurando and not j.solto and not b.is_empty() \
			and j.segurado_ms >= int(b["segurar_max_ms"]):
		_avisou_cansada = true
		mostrar_letreiro(tr("MAO_CANSADA"))

## Aro do firmar: depois de soltar a lança na Mira, até o toque ou o choque.
func _atualizar_aro(j: Justa) -> void:
	var f: Dictionary = j.configuracao()["impacto"].get("firmar", {})
	_aro.visible = not f.is_empty() and j.fases.fase == JustaFases.Fase.MIRA and j.solto and j.firmou == "" \
		and controlador.modo != "exibicao"
	if _aro.visible:
		var dur := j.fases.duracao_ms(JustaFases.Fase.MIRA)
		_aro.acompanhar(dur - j.fases.tempo_na_fase_ms, maxi(dur - j.t_soltou_ms, 1), int(f["janela_ms"]), int(f["perfeita_ms"]))

func _criar_botao_escudo() -> void:
	_botao_escudo = Button.new()
	_botao_escudo.name = "BotaoEscudo"
	_botao_escudo.focus_mode = Control.FOCUS_NONE
	_botao_escudo.theme_type_variation = &"BotaoOuro"
	_botao_escudo.icon = ArteUi.textura("icone_escudo")
	_botao_escudo.expand_icon = false
	_botao_escudo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	# Acima do botão da habilidade, do mesmo tamanho.
	_botao_escudo.offset_left = botao.offset_left
	_botao_escudo.offset_right = botao.offset_right
	_botao_escudo.offset_bottom = botao.offset_top - 8.0
	_botao_escudo.offset_top = botao.offset_top - 8.0 - (botao.offset_bottom - botao.offset_top)
	_botao_escudo.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_botao_escudo.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_botao_escudo.visible = false
	_botao_escudo.pressed.connect(func(): if controlador: controlador.alternar_guarda())
	add_child(_botao_escudo)

func _criar_aro_firmar() -> void:
	_aro = AroFirmar.new()
	_aro.name = "AroFirmar"
	_aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aro.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_aro.offset_left = -60.0
	_aro.offset_right = 60.0
	_aro.offset_top = -190.0
	_aro.offset_bottom = -70.0
	_aro.visible = false
	var rotulo := Label.new()
	rotulo.text = tr("FIRMAR_DICA")
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	rotulo.offset_left = -80.0
	rotulo.offset_right = 80.0
	rotulo.offset_top = -4.0
	rotulo.offset_bottom = 20.0
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aro.add_child(rotulo)
	add_child(_aro)

func _ao_apertar_botao() -> void:
	if controlador:
		controlador.ativar_habilidade()

func _ao_comecar_passada(numero: int) -> void:
	compasso.comecar()
	if numero != 1:
		return
	var j := controlador.justa
	resultado.visible = false
	if _raios:
		_raios.visible = false
	_armadura_inicial_jogador = _soma_armadura(j.lado_jogador)
	_armadura_inicial_rival = _soma_armadura(j.lado_rival)
	plaquinha_jogador.definir(tr(controlador.nome_jogador if controlador.nome_jogador != "" else "JUSTA_NOME_JOGADOR"), controlador.arena.jogador.cor_casa, controlador.arena.jogador.brasao_textura())
	plaquinha_rival.definir(tr(controlador.nome_rival) if controlador.nome_rival != "" else "", controlador.arena.rival.cor_casa, controlador.arena.rival.brasao_textura())
	barra.definir_casas(controlador.arena.jogador.brasao_textura(), controlador.arena.jogador.cor_casa,
		controlador.arena.rival.brasao_textura(), controlador.arena.rival.cor_casa)
	plaquinha_jogador.definir_retrato(controlador.arena.jogador.camadas())
	plaquinha_rival.definir_retrato(controlador.arena.rival.camadas())

## Exibição: o arauto explica cada fase. Tutorial: a dica da fase fica na tela.
func _ao_mudar_fase(f: JustaFases.Fase, _anterior: JustaFases.Fase, _p: int) -> void:
	var nome := JustaFases.NOMES_FASE[f].to_upper()
	match controlador.modo:
		"exibicao":
			_dica.text = tr("ARAUTO_EXIBICAO_" + nome) if f != JustaFases.Fase.FIM else ""
		"tutorial":
			_dica.text = tr("DICA_" + nome) if f != JustaFases.Fase.FIM else ""
		"disputa", "livre":
			# Na apresentação o arauto anuncia o título do jogador (3.21) e lê a
			# provocação do campeão e os desafios.
			var linhas: Array[String] = []
			if f == JustaFases.Fase.APRESENTACAO and controlador.justa.fases.passada <= 1:
				if controlador.anuncio_titulo != "":
					linhas.append(controlador.anuncio_titulo)
				if controlador.provocacao != "":
					linhas.append(tr("ARAUTO_PROVOCACAO").format({"texto": tr(controlador.provocacao)}))
				for d: String in controlador.desafios:
					linhas.append(tr("DESAFIO_" + d.to_upper()))
			_dica.text = "\n".join(linhas)
		_:
			_dica.text = ""
	_dica.visible = _dica.text != ""

func _ao_avaliar_largada(_p: int, qualidade: String, reacao: int, queimada: bool) -> void:
	mostrar_largada(qualidade, reacao, queimada)

## Aviso da largada logo depois dela: título na cor da qualidade, o motivo
## (reação em ms, queimada, sem toque) e o efeito na passada, com os números
## de galope.json (velocidade e mira) e impacto.json (teto da derrubada).
func mostrar_largada(qualidade: String, reacao: int, queimada: bool) -> void:
	if not COR_LARGADA.has(qualidade):
		return
	var cfg := controlador.justa.configuracao() if controlador and controlador.justa else Justa.carregar_configuracao()
	var l: Dictionary = cfg["galope"]["largada"]
	var teto := int(Impacto.derrubada_da_largada(cfg["impacto"], qualidade)["teto_milesimos"]) / 10
	var vel := absi(int(l["velocidade_inicial_pct"][qualidade]) - 100)
	var efeito := tr("LARGADA_EFEITO_" + qualidade.to_upper()).format(
		{"vel": vel, "prec": int(l["bonus_precisao_pct"][qualidade]), "teto": teto})
	var motivo: String
	if queimada:
		motivo = tr("LARGADA_MOTIVO_QUEIMADA")
	elif qualidade == "ruim" and reacao == 0:
		motivo = tr("LARGADA_MOTIVO_SEM_TOQUE")
	elif qualidade == "ruim":
		motivo = tr("LARGADA_MOTIVO_TARDE").format({"ms": reacao})
	else:
		motivo = tr("LARGADA_MOTIVO_REACAO").format({"ms": reacao})
	_largada_titulo.text = tr("LARGADA_" + qualidade.to_upper())
	_largada_titulo.add_theme_color_override("font_color", COR_LARGADA[qualidade])
	_largada_detalhe.text = motivo + "\n" + efeito
	_aviso_largada.visible = true
	_aviso_largada.modulate.a = 1.0
	_tempo_largada = duracao_largada
	# Entra com um pulo curto (escala), centrado.
	_aviso_largada.pivot_offset = _aviso_largada.size * 0.5
	_aviso_largada.scale = Vector2(1.15, 1.15)
	create_tween().tween_property(_aviso_largada, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## No canto direito, acima do botão: não cobre o cavaleiro nem o compasso.
func _criar_aviso_largada() -> void:
	_aviso_largada = PanelContainer.new()
	_aviso_largada.name = "AvisoLargada"
	_aviso_largada.theme_type_variation = "Cartao"
	_aviso_largada.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_largada.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_aviso_largada.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_aviso_largada.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_aviso_largada.offset_right = -12.0
	_aviso_largada.offset_left = -372.0
	_aviso_largada.offset_top = BASE_AVISO_LARGADA
	_aviso_largada.offset_bottom = BASE_AVISO_LARGADA
	var coluna := Ui.coluna(0)
	coluna.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso_largada.add_child(coluna)
	_largada_titulo = Ui.rotulo("", "Titulo", false)
	_largada_detalhe = Ui.rotulo("")
	for r: Label in [_largada_titulo, _largada_detalhe]:
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		coluna.add_child(r)
	_aviso_largada.visible = false
	add_child(_aviso_largada)
	_encolher(_aviso_largada, BASE_AVISO_LARGADA)
	_encolher(resultado, 20.0)

## Um texto que quebra linha nasce alto e o painel não encolhe sozinho: a cada
## mudança do tamanho mínimo, volta a caber justo no conteúdo.
func _encolher(p: Control, topo: float) -> void:
	p.minimum_size_changed.connect((func():
		p.offset_top = topo
		p.offset_bottom = topo), CONNECT_DEFERRED)

## Letreiro sempre que uma habilidade dispara (GDD): a ativa ao acionar, a
## passiva quando desvia o golpe.
func _ao_ativar_habilidade(_p: int, lado: String, nome: String) -> void:
	if lado == "jogador":
		mostrar_letreiro(tr("HABILIDADE_" + nome.to_upper()))
	else:
		mostrar_letreiro(tr("HABILIDADE_DO_RIVAL").format({"nome": tr("HABILIDADE_" + nome.to_upper())}))

func _ao_resolver_impacto(_p: int, jog: Dictionary, riv: Dictionary, _d: JustaFases.Lado, _q: JustaFases.Lado) -> void:
	var partes: Array[String] = []
	if str(riv.get("habilidade_bloqueio", "")) != "":
		partes.append(tr("HABILIDADE_DISPAROU").format({"nome": tr("HABILIDADE_" + str(riv["habilidade_bloqueio"]).to_upper())}))
	if str(jog.get("habilidade_bloqueio", "")) != "":
		partes.append(tr("HABILIDADE_DO_RIVAL").format({"nome": tr("HABILIDADE_" + str(jog["habilidade_bloqueio"]).to_upper())}))
	if jog["falta"]:
		partes.append(tr("GOLPE_FALTA"))
	elif jog["zona"] == Mira.ERRO:
		partes.append(tr("GOLPE_ERRO"))
	else:
		if jog["bloqueado"]:
			partes.append(tr("GOLPE_BLOQUEADO"))
		partes.append("%s +%d" % [tr("GOLPE_" + str(jog["zona_final"]).to_upper()), jog["pontos"]])
	if jog["derrubou"]:
		partes.append(tr("GOLPE_DERRUBOU"))
	if riv["derrubou"]:
		partes.append(tr("GOLPE_CAIU_SOLTO" if _solto_na_sela() else "GOLPE_CAIU"))
	elif riv["zona"] != Mira.ERRO and controlador.justa and controlador.justa.firmou in ["perfeita", "boa"]:
		partes.append(tr("FIRMAR_" + controlador.justa.firmou.to_upper()))
	mostrar_letreiro("  ".join(partes))

## O compasso do jogador nesta passada ficou abaixo do que segura na sela?
func _solto_na_sela() -> bool:
	var j := controlador.justa if controlador else null
	return j != null and Impacto.firmeza(j.configuracao()["impacto"], j.jogador.ritmo_milesimos()) < 0

func _ao_terminar(vencedor: JustaFases.Lado, motivo: String, pj: int, pr: int) -> void:
	match vencedor:
		JustaFases.Lado.JOGADOR: resultado_titulo.text = tr("RESULTADO_VITORIA")
		JustaFases.Lado.RIVAL: resultado_titulo.text = tr("RESULTADO_DERROTA")
		_: resultado_titulo.text = tr("RESULTADO_EMPATE")
	var linhas: Array[String] = ["%s · %d × %d" % [tr("MOTIVO_" + motivo.to_upper()), pj, pr]]
	resultado_dica.text = tr("JUSTA_TOQUE_DE_NOVO")
	if controlador.modo in ["exibicao", "tutorial"]:
		resultado_dica.text = tr("INICIO_TOQUE_PARA_SEGUIR")
	if controlador.modo == "exibicao":
		resultado_titulo.text = tr("EXIBICAO_FIM")
	Ui.limpar(_estrelas)
	Ui.limpar(_premios)
	var r: Dictionary = controlador.resultado_disputa
	if not r.is_empty():
		resultado_dica.text = tr("PVE_TOQUE_PARA_VOLTAR")
		_montar_premios(r)
		linhas.append_array(_linhas_da_disputa(r))
	_estrelas.visible = _estrelas.get_child_count() > 0
	_premios.visible = _premios.get_child_count() > 0
	resultado_motivo.text = "\n".join(linhas)
	_botao_dobrar(r)
	_dica.visible = false
	_aviso_largada.visible = false
	_abrir_resultado(vencedor == JustaFases.Lado.JOGADOR)

## Estrelas e etiquetas do que foi ganho.
func _montar_premios(r: Dictionary) -> void:
	if r.get("venceu", false) and not r.get("pvp", false):
		for i in 3:
			_estrelas.add_child(Ui.icone("estrela" if i < int(r["estrelas"]) else "estrela_vazia", 52))
	if int(r.get("ouro", 0)) > 0:
		_premios.add_child(Ui.chip("ouro", "+%d" % int(r["ouro"])))
	if int(r.get("xp", 0)) > 0:
		_premios.add_child(Ui.chip("xp", tr("UI_MAIS_XP").format({"n": int(r["xp"])})))
	var mats: Dictionary = r.get("materiais", {})
	for m: String in mats:
		_premios.add_child(Ui.chip(Ui.ICONES.get(m, "sucata"), "+%d %s" % [int(mats[m]), tr("MATERIAL_" + m.to_upper())]))
	for b: Dictionary in r.get("baus", []):
		if not b["cheio"]:
			_premios.add_child(Ui.chip("bau", tr("BAU_" + str(b["tipo"]).to_upper()), "Destaque"))
	if str(r.get("projeto", "")) != "":
		_premios.add_child(Ui.chip("projeto", tr("CONJUNTO_" + str(r["projeto"]).to_upper()), "Destaque"))
	for c in _premios.find_children("*", "Control", true, false) + _estrelas.get_children():
		(c as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE

## O que não cabe em etiqueta: nível, torneio, liga, região, campeão.
func _linhas_da_disputa(r: Dictionary) -> Array[String]:
	var linhas: Array[String] = []
	# Campeões: a frase dele quando cai, o troféu da primeira vitória e a revanche.
	var frase := str(controlador.rival_info.get("frase_derrota", ""))
	if r.get("venceu", false) and frase != "":
		linhas.append(tr(frase))
	for n: int in r.get("niveis", []):
		linhas.append(tr("PVE_SUBIU_NIVEL").format({"nivel": n}))
	if r.get("torneio_concluido", false):
		linhas.append(tr("PVE_TORNEIO_VENCIDO"))
	if r.get("pvp", false):
		var pos := RegraLiga.posicao(int(r["pontos"]), Balanceamento.ler("economia")["ligas"])
		linhas.append(tr("PVP_PONTOS").format({"delta": "%+d" % (int(r["pontos"]) - int(r["pontos_antes"])),
			"liga": tr("LIGA_" + str(pos["nome"]).to_upper()), "divisao": pos["divisao"]}))
		if not (r.get("premio", {}) as Dictionary).is_empty():
			linhas.append(tr("PVP_PREMIO_CAMPEONATO"))
	for b: Dictionary in r.get("baus", []):
		if b["cheio"]:
			linhas.append(tr("PVE_BAU_CHEIO").format({"bau": tr("BAU_" + str(b["tipo"]).to_upper()), "ouro": b["ouro"]}))
	if str(r.get("regiao_nova", "")) != "":
		linhas.append(tr("PVE_REGIAO_LIBERADA").format({"regiao": tr("REGIAO_" + str(r["regiao_nova"]).to_upper())}))
	if r.get("venceu", false) and str(r.get("revanche", "")) != "":
		linhas.append(tr("REVANCHE_VENCEU"))
	if str(r.get("trofeu", "")) != "":
		linhas.append(tr("TROFEU_NOVO").format({"campeao": tr("RIVAL_" + str(r["trofeu"]).to_upper()),
			"peca": tr("ITEM_" + str(r["peca_trofeu"]).to_upper())}))
	return linhas

## O cartão cai no lugar; na vitória, raios de luz atrás e as estrelas saltam uma a uma.
func _abrir_resultado(venceu: bool) -> void:
	if _raios == null:
		_raios = RaiosLuz.new()
		_raios.name = "Raios"
		_raios.set_anchors_preset(Control.PRESET_CENTER)
		add_child(_raios)
		move_child(_raios, resultado.get_index())
	_raios.visible = venceu
	resultado.visible = true
	resultado.modulate.a = 0.0
	(func():
		resultado.pivot_offset = resultado.size * 0.5
		resultado.scale = Vector2(0.8, 0.8)
		var t := create_tween()
		t.tween_property(resultado, "modulate:a", 1.0, 0.12)
		t.parallel().tween_property(resultado, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for e: Control in _estrelas.get_children():
			e.pivot_offset = e.size * 0.5
			e.scale = Vector2.ZERO
			t.tween_property(e, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)).call_deferred()

## Dobrar o ouro da vitória com um anúncio (3.19; opcional, nunca forçado).
func _botao_dobrar(r: Dictionary) -> void:
	var b := get_node_or_null("Resultado/Coluna/Dobrar") as Button
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if b == null:
		b = Ui.botao("", "BotaoVerde", "ouro")
		b.name = "Dobrar"
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		b.pressed.connect(func():
			var an := get_node_or_null("/root/Anuncios") as ServicoAnuncios
			if an:
				var res: Dictionary = await an.assistir("dobrar_vitoria")
				b.visible = false
				resultado_dica.text = tr("ANUNCIO_DOBROU").format({"ouro": res["recompensa"]["ouro"]}) if res["ok"] else tr("ERRO_" + str(res["erro"]).to_upper()))
		$Resultado/Coluna.add_child(b)
		$Resultado/Coluna.move_child(b, resultado_dica.get_index())
	b.visible = jog != null and r.get("venceu", false) and int(r.get("ouro", 0)) > 0 and jog.pode_recompensa_anuncio("dobrar_vitoria")["ok"]
	if b.visible:
		b.text = TelaBaus.texto_anuncio(jog, "ANUNCIO_DOBRAR")

func mostrar_letreiro(texto: String) -> void:
	letreiro.text = texto
	letreiro.visible = true
	_tempo_letreiro = duracao_letreiro
	_ajustar_letreiro()

## Peças de armadura = todo o equipamento menos a lança.
static func _soma_armadura(lado: Dictionary) -> int:
	var soma := 0
	var equip: Dictionary = lado.get("equipamento", {})
	for peca: String in equip:
		if peca != "lanca":
			soma += int(equip[peca].get("durabilidade", 0))
	return soma

static func _fracao_armadura(lado: Dictionary, inicial: int) -> float:
	return 1.0 if inicial <= 0 else float(_soma_armadura(lado)) / inicial

## Molduras do tema nos rótulos soltos: placar, letreiro e dica.
func _vestir_arte() -> void:
	var placar_ := $Topo/Centro/Placar as Label
	var c := get_theme_stylebox("panel", "Cartao").duplicate() as StyleBox
	c.content_margin_left = 24
	c.content_margin_right = 24
	c.content_margin_top = 0
	c.content_margin_bottom = 4
	placar_.add_theme_stylebox_override("normal", c)
	$Letreiro.add_theme_stylebox_override("normal", get_theme_stylebox("panel", "Faixa"))
	var d := get_theme_stylebox("panel", "Chip").duplicate() as StyleBox
	d.content_margin_left = 14
	d.content_margin_right = 14
	d.content_margin_top = 4
	d.content_margin_bottom = 6
	$Dica.add_theme_stylebox_override("normal", d)

func _ajustar_letreiro() -> void:
	letreiro.reset_size()
	letreiro.position.x = (size.x - letreiro.size.x) * 0.5
	letreiro.pivot_offset = letreiro.size * 0.5
	letreiro.scale = Vector2(1.3, 1.3)
	create_tween().tween_property(letreiro, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
