class_name Vila
extends Node2D
## Tela principal: a vila vista de cima, sem andar livre (Pacote 2.5, GDD A
## vila). Tocar num prédio abre a tela dele (por enquanto um painel comum com
## nível, estado e melhoria; cada prédio ganha a tela própria nos prompts
## seguintes). Prédio com algo pronto: tocar conclui. Prédio bloqueado mostra
## o nível que libera. Tudo que muda dados passa pelo serviço Jogador.

signal abrir_justa
## O retrato do topo abre o perfil; de lá, os Equipamentos.
signal retrato_tocado

const ARRASTO_MIN_PADRAO := 14.0

const CENA_PREDIO := preload("res://game/scenes/village/predio_vila.tscn")

var predios := {}  ## nome -> PredioVila
var aberto := ""   ## prédio com o painel aberto

var _jog: ServicoJogador
@onready var vida: VidaVila = $Vida
@onready var ambiente: AmbienteVila = $Ambiente
var _acumulado := 0.0
var _retrato: RetratoCabeca
var _chave_topo := ""
var _toque_inicio := Vector2.INF  ## onde o dedo apertou (INF = sem dedo)
var _arrastou := false
var _arrasto_min := ARRASTO_MIN_PADRAO

@onready var _topo: HBoxContainer = $Interface/Topo
@onready var _topo_nome: Label = $Interface/Topo/Ficha/Linha/Identidade/Nome
@onready var _topo_nivel: Label = $Interface/Topo/Ficha/Linha/Identidade/Linha/Nivel
@onready var _topo_xp: ProgressBar = $Interface/Topo/Ficha/Linha/Identidade/Linha/Xp
@onready var _topo_retrato: Button = $Interface/Topo/Ficha/Linha/Retrato
@onready var _topo_brasao: TextureRect = $Interface/Topo/Ficha/Linha/Brasao
@onready var _justar: Button = $Interface/Justar
@onready var _justar_titulo: Label = $Interface/Justar/Linha/Coluna/Titulo
@onready var _justar_contra: Label = $Interface/Justar/Linha/Coluna/Contra
@onready var _camera: Camera2D = $Camera
@onready var _painel: PanelContainer = $Interface/Painel
@onready var _cab: CabecalhoTela = $Interface/Painel/Coluna/Cabecalho
@onready var _figura: TextureRect = $Interface/Painel/Coluna/Corpo/Nicho/Figura
@onready var _nivel: Label = $Interface/Painel/Coluna/Corpo/Coluna/Nivel
@onready var _estado: Label = $Interface/Painel/Coluna/Corpo/Coluna/Estado
@onready var _melhorar: Button = $Interface/Painel/Coluna/Botoes/Melhorar
@onready var _acao: Button = $Interface/Painel/Coluna/Botoes/Acao
@onready var _letreiro: Label = $Interface/Letreiro
@onready var tela_treino: TelaTreino = $Interface/TelaTreino
@onready var tela_perfil: TelaPerfil = $Interface/TelaPerfil
## Tela de Equipamentos criada só na primeira vez que é usada (3.25: os
## retratos grandes custavam ~80 ms na abertura da vila).
const CENA_EQUIPAMENTOS := preload("res://game/scenes/ui/tela_equipamentos.tscn")
var _tela_equipamentos: TelaEquipamentos
var tela_equipamentos: TelaEquipamentos:
	get:
		if _tela_equipamentos == null:
			_tela_equipamentos = CENA_EQUIPAMENTOS.instantiate()
			_tela_equipamentos.visible = false
			$Interface.add_child(_tela_equipamentos)
			_som_da_tela(_tela_equipamentos)
			if paineis:
				paineis.registrar(_tela_equipamentos)
			$Interface.move_child(_tela_equipamentos, $Interface/TelaTreino.get_index() + 1)
		return _tela_equipamentos
## Ficha do adversário (antes de toda justa do PvE e do PvP) e tela de duelo
## (antes de um campeão), por cima de tudo; criadas na primeira vez.
var paineis: GerenciadorPaineis
var _ficha: FichaAdversario
var _duelo: DueloCampeao
## O que Lutar faz na ficha aberta agora.
var _ao_lutar := Callable()
var _ficha_volta_dos_equipamentos := false
@onready var tela_torneios: TelaTorneios = $Interface/TelaTorneios
@onready var tela_baus: TelaBaus = $Interface/TelaBaus
@onready var tela_forja: TelaForja = $Interface/TelaForja
@onready var tela_habilidades: TelaHabilidades = $Interface/TelaHabilidades
@onready var tela_missoes: TelaMissoes = $Interface/TelaMissoes
@onready var _botao_missoes: Button = $Interface/Topo/Botoes/Missoes
@onready var cena_historia: CenaHistoria = $Interface/CenaHistoria
@onready var tela_configuracoes: TelaConfiguracoes = $Interface/TelaConfiguracoes
@onready var tela_liga: TelaLiga = $Interface/TelaLiga
@onready var tela_loja: TelaLoja = $Interface/TelaLoja
@onready var tela_social: TelaSocial = $Interface/TelaSocial
@onready var _botao_social: Button = $Interface/Topo/Botoes/Social
var tela_nivel: TelaNivel
@onready var janela_oferta: JanelaOferta = $Interface/JanelaOferta
@onready var _botao_baus: Button = $Interface/Topo/Botoes/Baus

## A vila é a cena principal do som: o que a cena anterior tocava para antes
## de os filhos (ambiente, chuva) pedirem o seu.
func _enter_tree() -> void:
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio:
		audio.trocar_cena("vila")

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio:
		audio.musica("tema_vila")
	var vila := Balanceamento.carregar("vila")
	_ajustar_camera(vila["camera"])
	for nome: String in vila["ordem"]:
		var p: PredioVila = CENA_PREDIO.instantiate()
		$Predios.add_child(p)
		p.configurar(nome, vila["predios"][nome])
		p.ajustar_rotulos(ceili(float(vila["camera"]["fonte_rotulo_px"]) / _camera.zoom.x))
		predios[nome] = p
	_painel.visible = false
	_letreiro.text = ""
	_melhorar.pressed.connect(func(): melhorar(aberto))
	_cab.fechar.connect(fechar_painel)
	_justar.pressed.connect(justar_agora)
	tela_perfil.melhorar_pedido.connect(func(r): if r["ok"]: _registrar_melhoria("casa_senhorial", r))
	tela_perfil.abrir_equipamentos.connect(func(): tela_perfil.fechar(); tela_equipamentos.abrir())
	# Antes de justar: a ficha do adversário (e o duelo, se for campeão).
	tela_torneios.pedir_justa.connect(func(t, i): preparar_luta(_jog.preparar_disputa(t, i)["rival"],
		func(): return _jog.preparar_disputa(t, i)["rival"], func(): tela_torneios.justar_direto(i)))
	tela_torneios.pedir_revanche.connect(pedir_revanche)
	tela_perfil.pedir_revanche.connect(func(c): tela_perfil.fechar(); pedir_revanche(c))
	tela_liga.pedir_justa.connect(func(): preparar_luta(_jog.preparar_pvp().get("rival", {}),
		func(): return _jog.preparar_pvp().get("rival", {}), func(): (get_node("/root/Fluxo") as FluxoTelas).justar_pvp()))
	_acao.pressed.connect(func(): fechar_painel(); tela_torneios.abrir(); abrir_justa.emit())
	_botao_baus.pressed.connect(func(): fechar_painel(); tela_baus.abrir())
	_topo_retrato.pressed.connect(func(): fechar_painel(); tela_perfil.abrir(); retrato_tocado.emit())
	_botao_social.pressed.connect(func(): fechar_painel(); tela_social.abrir())
	($Interface/Topo/Botoes/Config as Button).pressed.connect(func(): fechar_painel(); tela_configuracoes.abrir())
	_botao_missoes.pressed.connect(func(): fechar_painel(); tela_missoes.abrir("login" if _jog.login_hoje()["pode"] else "diarias"))
	tela_forja.abrir_equipamentos.connect(func(): tela_equipamentos.abrir())
	tela_treino.abrir_habilidades.connect(func(): tela_treino.fechar(); tela_habilidades.abrir())
	janela_oferta.ver.connect(func(_id): fechar_painel(); tela_loja.abrir("ofertas"))
	_icones_do_topo()
	_montar_topo()
	_chao_com_arte()
	_cores_vivas()
	var bandeirolas := Bandeirolas.new()
	bandeirolas.name = "Bandeirolas"
	add_child(bandeirolas)
	bandeirolas.configurar(ambiente.configuracao()["bandeirolas"])
	for t in $Interface.get_children():
		_som_da_tela(t)
	paineis = GerenciadorPaineis.new()
	paineis.name = "Paineis"
	add_child(paineis)
	paineis.configurar($Interface)
	paineis.todos_fechados.connect(atualizar)
	tela_nivel = TelaNivel.new()
	$Interface.add_child(tela_nivel)
	paineis.registrar(tela_nivel)
	_jog.mudou.connect(func(_s): atualizar(); vida.atualizar())
	vida.configurar(self, _jog)
	cena_historia.terminou.connect(_ao_terminar_cena)
	tocar_historia.call_deferred()
	var notif := get_node_or_null("/root/Notificacoes") as ServicoNotificacoes
	if notif:
		notif.pronto.connect(func(t): mostrar_letreiro(tr("NOTIF_" + str(t["tipo"]).to_upper())))
	atualizar()

## Textos fixos (montados uma vez no _ready) refeitos quando o idioma muda com a
## vila aberta; o resto é refeito por atualizar().
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_fixos()
		atualizar()

## Som das telas (GDD A vila > Som dos prédios): toda tela aberta por cima da
## vila avisa o Audio pela visibilidade, então qualquer caminho de abrir ou
## fechar (botão, outra tela, troca de prédio) para o ambiente e os efeitos da
## tela que saiu e devolve o da vila. O nome é o do prédio nas telas de prédio.
func _som_da_tela(t: Node) -> void:
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio == null or not (t is Control) or not (str(t.name).begins_with("Tela") or t.name == "CenaHistoria"):
		return
	var aberta := {"nome": ""}
	(t as Control).visibility_changed.connect(func():
		if (t as Control).visible:
			aberta["nome"] = nome_da_tela_som(t)
			audio.entrar_tela(aberta["nome"])
		elif aberta["nome"] != "":
			audio.sair_tela(aberta["nome"])
			aberta["nome"] = "")
	if (t as Control).visible:
		aberta["nome"] = nome_da_tela_som(t)
		audio.entrar_tela(aberta["nome"])

## Nome da tela para o som: o prédio (treino, forja) ou o nó em snake_case.
static func nome_da_tela_som(t: Node) -> String:
	if t is TelaTreino or t is TelaForja:
		return str(t.get("predio"))
	return str(t.name).to_snake_case()

## Chão da vila com arte (ChaoVila); trilhas até a frente de cada prédio.
func _chao_com_arte() -> void:
	var chao := ChaoVila.new()
	chao.name = "Arte"
	$Chao.add_child(chao)
	$Chao.move_child(chao, 0)
	var destinos := []
	var predios := []
	for p: PredioVila in $Predios.get_children():
		destinos.append(p.position + Vector2(0, p.tamanho.y * 0.45))
		predios.append({"nome": p.nome, "pos": p.position, "tam": p.tamanho})
	if chao.montar(destinos, predios, ambiente.configuracao().get("chao", {})):
		for f in $Chao.get_children():
			if f.is_in_group("provisorio"):
				f.visible = false
	else:
		chao.queue_free()

## Chão e prédios com a paleta da arena (clara, saturada): o shader vivificar,
## com a grama mais amarelada que a do resto (ambiente.json > paleta).
func _cores_vivas() -> void:
	var grama := ambiente.material_vivo("tom_grama")
	var predios_mat := ambiente.material_vivo("tom_predios")
	for n in $Chao.find_children("*", "CanvasItem", true, false):
		if n is Sprite2D or n is Line2D or n is Polygon2D:
			n.material = grama if (n.get_parent().name == "Arte" and n is Sprite2D and (n as Sprite2D).region_enabled) else predios_mat
	# Telhado de cada prédio tingido com uma cor da arena (shader, só nos pixels de telha).
	var telhados: Dictionary = ambiente.configuracao()["paleta"].get("telhados", {})
	for p: PredioVila in $Predios.get_children():
		var m := ambiente.material_vivo("tom_predios")
		if telhados.has(p.nome):
			m.set_shader_parameter("cor_telhado", Color(str(telhados[p.nome])))
			m.set_shader_parameter("forca_telhado", float(ambiente.configuracao()["paleta"].get("forca_telhado", 0.0)))
		p.get_node("Sprite").material = m

var _recursos := {}  ## ouro/gemas -> Label do número (etiqueta com ícone)
var _avisos := {}  ## botão do topo -> selo "!" no canto

## Topo da vila (GDD A vila > Interface legível no celular): à esquerda a ficha
## (retrato, brasão, nome, nível com a barra de XP); à direita ouro e gemas e
## os quatro botões de ícone, com o selo "!" no canto. O meio fica livre para
## a casa senhorial aparecer.
func _icones_do_topo() -> void:
	var caixa: VBoxContainer = $Interface/Topo/Recursos
	for par in [["ouro", "ouro", "VILA_OURO_DICA"], ["gemas", "gema", "VILA_GEMAS_DICA"]]:
		var c := Ui.chip(par[1], "0")
		c.name = str(par[0]).capitalize()
		c.set_meta("dica", par[2])
		c.size_flags_horizontal = Control.SIZE_SHRINK_END
		caixa.add_child(c)
		_recursos[par[0]] = c.find_child("Texto", true, false)
	for b in [[_botao_missoes, "icone_missoes"], [_botao_social, "icone_ordem"], [_botao_baus, "icone_bau"],
			[$Interface/Topo/Botoes/Config as Button, "icone_config"]]:
		var bt: Button = b[0]
		bt.icon = ArteUi.textura(b[1])
		var aviso := Ui.marca_aviso()
		aviso.visible = false
		bt.add_child(aviso)
		_avisos[bt] = aviso
	_fixos()

## Textos que não mudam com os dados (refeitos ao trocar o idioma).
func _fixos() -> void:
	for c in $Interface/Topo/Recursos.get_children():
		(c as Control).tooltip_text = tr(str(c.get_meta("dica")))
	_botao_missoes.tooltip_text = tr("VILA_MISSOES")
	_botao_social.tooltip_text = tr("VILA_SOCIAL")
	($Interface/Topo/Botoes/Config as Button).tooltip_text = tr("VILA_CONFIG_DICA")
	_topo_retrato.tooltip_text = tr("VILA_RETRATO_DICA")
	_justar_titulo.text = tr("VILA_JUSTAR")
	_chave_justar = ""

var _chave_justar := ""

## Botão principal: a próxima disputa do circuito, com o nome do rival.
func _atualizar_justar() -> void:
	_justar.visible = _jog.predio_liberado("arena") and (paineis == null or not janela_oferta.visible)
	if not _justar.visible:
		return
	var d := _jog.proxima_disputa()
	var chave := str(d.get("rival", "-"))
	if chave == _chave_justar:
		return
	_chave_justar = chave
	_justar_contra.text = tr("RIVAL_" + chave.to_upper()) if not d.is_empty() else tr("VILA_JUSTAR_LIVRE")

## Abre a chave do torneio certo já com a ficha do próximo adversário (Voltar
## devolve a chave); com o circuito vencido, abre a lista de torneios.
func justar_agora() -> void:
	var d := _jog.proxima_disputa()
	fechar_painel()
	tela_torneios.abrir()
	if not d.is_empty():
		tela_torneios.mostrar_disputa(d["torneio"], d["indice"])

## Camera da vila: aproxima (zoom), começa no centro dos prédios e só deixa
## ver o que está dentro dos limites do mapa (vila.json > camera).
func _ajustar_camera(cfg: Dictionary) -> void:
	_camera.zoom = Vector2.ONE * float(cfg["zoom"])
	_camera.position = Vector2(float(cfg["centro"][0]), float(cfg["centro"][1]))
	var l: Array = cfg["limites"]
	_camera.limit_left = int(l[0])
	_camera.limit_top = int(l[1])
	_camera.limit_right = int(l[2])
	_camera.limit_bottom = int(l[3])
	_camera.reset_smoothing()
	_arrasto_min = float(cfg.get("arrasto_min_px", ARRASTO_MIN_PADRAO))

## Atualiza prédios e topo a partir dos dados (e o painel aberto).
func atualizar() -> void:
	_atualizar_topo()
	_atualizar_justar()
	# Oferta nova (GDD: janela que fecha com um toque, sem bloquear).
	_festejar_nivel.call_deferred()
	if not janela_oferta.visible and (paineis == null or paineis.nenhum_aberto()):
		var of := _jog.oferta_nova()
		if not of.is_empty():
			janela_oferta.mostrar(of, tela_loja.texto_conteudo(of["conteudo"]))
	var m := _jog.missoes()
	var prontas: int = (m["diarias"] + m["semanais"]).filter(func(x): return x["pronta"]).size() + (1 if _jog.login_hoje()["pode"] else 0)
	_avisos[_botao_missoes].visible = prontas > 0
	for c: String in _jog.conquistas_novas():
		mostrar_letreiro(tr("VILA_CONQUISTA").format({"conquista": tr("CONQUISTA_" + c.to_upper())}))
	_avisos[_botao_social].visible = _jog.social_alerta()
	_jog.atualizar_ajudas()
	var prontos := _jog.baus().filter(func(b): return _jog.bau_pronto(b["id"])).size()
	_botao_baus.tooltip_text = tr("VILA_BAUS").format({"n": _jog.baus().size(), "max": int(_jog.cfg_baus()["espacos"])})
	_avisos[_botao_baus].visible = prontos > 0
	for nome: String in predios:
		var p: PredioVila = predios[nome]
		p.bloqueado = not _jog.predio_liberado(nome)
		p.nivel = maxi(_jog.predio_nivel(nome), 1)
		p.pode_melhorar = not p.bloqueado and _jog.pode_melhorar(nome)["ok"]
		if nome == "guilda":
			p.aplicar_brasao(_jog.brasao_da_ordem())  # {} sem ordem: estandarte some
		# Balão: o timer que termina primeiro; "!" se algum já terminou.
		var ts := _jog.timers_do_predio(nome)
		ts.sort_custom(func(a, b): return int(a["termina_em"]) < int(b["termina_em"]))
		p.pronto = not ts.is_empty() and ServicoTempo.pronto(int(ts[0]["termina_em"]))
		if p.bloqueado:
			p.mostrar_cadeado(tr("VILA_ABRE_NIVEL").format({"nivel": int(Balanceamento.ler("vila")["predios"][nome]["libera_nivel"])}))
			continue
		p.mostrar_timer("" if ts.is_empty() or p.pronto else formatar_tempo(ServicoTempo.restante(int(ts[0]["termina_em"]))))
	if aberto != "":
		_preencher_painel(aberto)

func _process(delta: float) -> void:
	_acumulado += delta
	if _acumulado >= 0.25:
		_acumulado = 0.0
		atualizar()

## Topo da vila a partir dos dados: nome, nível com a barra de XP, ouro, gemas,
## retrato (cabeça com o elmo que usa) e brasão da casa.
func _atualizar_topo() -> void:
	var cav := _jog.cavaleiro()
	_topo_nome.text = cav["nome"] if cav["nome"] != "" else "—"
	_topo_nivel.text = tr("PERFIL_NIVEL").format({"nivel": cav["nivel"]}) + ("  VIP" if _jog.vip_ativo() else "")
	var tabela: Array = Balanceamento.ler("progressao")["xp_por_nivel"]
	var nivel := int(cav["nivel"])
	if nivel >= tabela.size():
		_topo_xp.max_value = 1
		_topo_xp.value = 1
		(_topo_xp.get_node("Texto") as Label).text = tr("PERFIL_NIVEL_MAXIMO")
	else:
		var base := int(tabela[nivel - 1]) if nivel > 1 else 0
		_topo_xp.max_value = maxi(int(tabela[nivel]) - base, 1)
		_topo_xp.value = clampi(int(cav["xp"]) - base, 0, int(_topo_xp.max_value))
		(_topo_xp.get_node("Texto") as Label).text = tr("VILA_XP").format({"xp": int(_topo_xp.value), "total": int(_topo_xp.max_value)})
	_recursos["ouro"].text = str(_jog.ouro())
	_recursos["gemas"].text = str(_jog.gemas())
	var chave := JSON.stringify([_jog.visual_das_pecas(), _jog.casa(), cav.get("rosto", ""), cav.get("cabelo", ""), cav.get("corpo", "")], "", true)
	if chave != _chave_topo:
		_chave_topo = chave
		_retrato.vestir(_jog)
		_topo_brasao.texture = GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(34, 44))

## Retrato vivo dentro do botão do topo.
func _montar_topo() -> void:
	_retrato = RetratoCabeca.new()
	_retrato.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_topo_retrato.add_child(_retrato)

func ficha() -> FichaAdversario:
	if _ficha == null:
		_ficha = FichaAdversario.new()
		_ficha.name = "FichaAdversario"
		_ficha.set_anchors_preset(Control.PRESET_CENTER)
		_ficha.offset_left = -450
		_ficha.offset_right = 450
		_ficha.offset_top = -262
		_ficha.offset_bottom = 262
		_ficha.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_ficha.grow_vertical = Control.GROW_DIRECTION_BOTH
		$Interface.add_child(_ficha)
		paineis.registrar(_ficha)
		_ficha.lutar.connect(_ao_lutar_na_ficha)
		_ficha.abrir_equipamentos.connect(func():
			_ficha.fechar()
			_ficha_volta_dos_equipamentos = true
			tela_equipamentos.abrir())
		tela_equipamentos.fechada.connect(func():
			if _ficha_volta_dos_equipamentos:
				_ficha_volta_dos_equipamentos = false
				_ficha.visible = true
				_ficha.atualizar())
	return _ficha

func duelo() -> DueloCampeao:
	if _duelo == null:
		_duelo = DueloCampeao.new()
		_duelo.name = "DueloCampeao"
		$Interface.add_child(_duelo)
		paineis.registrar(_duelo)
		_duelo.entrar.connect(func(): if _ao_lutar.is_valid(): _ao_lutar.call())
	return _duelo

## Ficha do adversário `rv` antes da justa. `refazer` devolve o rival de novo
## (depois de trocar o equipamento); `ao_lutar` abre a arena. Contra campeão
## (ou na revanche), a tela de duelo entra entre a ficha e a arena.
func preparar_luta(rv: Dictionary, refazer: Callable, ao_lutar: Callable) -> void:
	if rv.is_empty():
		ao_lutar.call()
		return
	_ao_lutar = ao_lutar
	ficha().abrir(rv, refazer)

func _ao_lutar_na_ficha() -> void:
	var rv := ficha().rival
	if rv.get("campeao", false):
		duelo().mostrar(rv)
	elif _ao_lutar.is_valid():
		_ao_lutar.call()

## Revanche heroica (da estante de troféus ou da chave do torneio): ficha, duelo e arena.
func pedir_revanche(campeao: String) -> void:
	var p := _jog.pode_revanche(campeao)
	if not p["ok"]:
		mostrar_letreiro(tr("ERRO_" + str(p["erro"]).to_upper()))
		return
	preparar_luta(_jog.preparar_revanche(campeao)["rival"], func(): return _jog.preparar_revanche(campeao)["rival"],
		func(): tela_torneios.revanche_direto(campeao))

func _unhandled_input(event: InputEvent) -> void:
	if (_tela_equipamentos and _tela_equipamentos.visible) or tela_treino.visible or tela_torneios.visible \
			or (_ficha and _ficha.visible) or (_duelo and _duelo.visible):
		_toque_inicio = Vector2.INF
		return
	# Arrastar com o dedo move a câmera; só vira toque no prédio se o dedo
	# soltar perto de onde apertou (arrasto_min_px).
	if event is InputEventScreenTouch:
		if event.pressed:
			_toque_inicio = event.position
			_arrastou = false
		else:
			var tocou := _toque_inicio != Vector2.INF and not _arrastou
			_toque_inicio = Vector2.INF
			if tocou:
				var nome := predio_em(get_canvas_transform().affine_inverse() * event.position)
				if nome != "":
					tocar_predio(nome)
					get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _toque_inicio != Vector2.INF:
		if not _arrastou and (event.position as Vector2).distance_to(_toque_inicio) >= _arrasto_min:
			_arrastou = true
		if _arrastou:
			_camera.position -= (event.relative as Vector2) / _camera.zoom.x
			get_viewport().set_input_as_handled()

## Prédio sob um ponto do mundo ("" se nenhum). O de baixo na tela ganha.
func predio_em(ponto: Vector2) -> String:
	var achado := ""
	var y := -INF
	for nome: String in predios:
		var p: PredioVila = predios[nome]
		if p.retangulo().has_point(ponto) and p.position.y > y:
			achado = nome
			y = p.position.y
	return achado

## Toca a próxima cena de história pendente (3.22), se houver.
## Subiu de nível (na justa, numa missão...): a festa espera a vila ficar livre.
func _festejar_nivel() -> void:
	if tela_nivel == null or _jog.niveis_a_festejar.is_empty() or not paineis.nenhum_aberto() or _jog.proxima_cena() != "":
		return
	var niveis := _jog.niveis_a_festejar.duplicate()
	_jog.niveis_a_festejar.clear()
	janela_oferta.fechar()
	tela_nivel.festejar(niveis)

func tocar_historia() -> void:
	var id := _jog.proxima_cena()
	if id != "" and not cena_historia.visible:
		fechar_painel()
		cena_historia.tocar(id)

## Ao terminar uma cena: avisa os companheiros que entraram e toca a próxima.
func _ao_terminar_cena(id: String) -> void:
	var h := _jog.cfg_historia()
	for c: String in h["companheiros"]:
		if h["companheiros"][c]["entra_na_cena"] == id:
			mostrar_letreiro(tr("VILA_COMPANHEIRO_ENTROU").format({"nome": tr(h["personagens"][c]["nome"])}))
	tocar_historia()

func tocar_predio(nome: String) -> void:
	if not _jog.predio_liberado(nome):
		var nivel := int(Balanceamento.carregar("vila")["predios"][nome]["libera_nivel"])
		mostrar_letreiro(tr("VILA_BLOQUEADO").format({"predio": tr("PREDIO_" + nome.to_upper()), "nivel": nivel}))
		return
	var t := _jog.timer_do_predio(nome, "melhoria")
	if not t.is_empty() and ServicoTempo.pronto(int(t["termina_em"])):
		if _jog.concluir_timer(t["id"])["ok"]:
			mostrar_letreiro(tr("VILA_MELHORIA_PRONTA").format({"predio": tr("PREDIO_" + nome.to_upper()), "nivel": t["nivel_novo"]}))
		return
	if nome in ["armeiro", "ferreiro"]:
		fechar_painel()
		tela_forja.abrir(nome)
		return
	if nome == "casa_senhorial":
		fechar_painel()
		tela_perfil.abrir()
		return
	if nome == "salao_liga":
		fechar_painel()
		tela_liga.abrir()
		return
	if nome == "guilda":
		fechar_painel()
		tela_social.abrir("ordem")
		return
	if nome == "loja":
		fechar_painel()
		tela_loja.abrir()
		return
	if nome in ["campo_treino", "estabulo"]:
		fechar_painel()
		tela_treino.abrir(nome)
		return
	abrir_painel(nome)

func abrir_painel(nome: String) -> void:
	aberto = nome
	_preencher_painel(nome)
	_painel.visible = true

func fechar_painel() -> void:
	aberto = ""
	_painel.visible = false

func melhorar(nome: String) -> void:
	var r := _jog.melhorar_predio(nome)
	if not r["ok"]:
		mostrar_letreiro(tr("ERRO_" + str(r["erro"]).to_upper()))
		return
	_registrar_melhoria(nome, r)

func _registrar_melhoria(nome: String, r: Dictionary) -> void:
	var m := get_node_or_null("/root/Metricas") as ServicoMetricas
	if m:
		m.registrar("predio_melhorado", {"predio": nome, "para_nivel": _jog.predio_nivel(nome) + 1, "ouro": r.get("ouro", 0)})

func _preencher_painel(nome: String) -> void:
	_cab.titulo = tr("PREDIO_" + nome.to_upper())
	_figura.texture = (predios[nome] as PredioVila).figura()
	_nivel.text = tr("VILA_NIVEL").format({"nivel": _jog.predio_nivel(nome), "teto": _jog.teto_predio(nome)})
	var t := _jog.timer_do_predio(nome, "melhoria")
	var p := _jog.pode_melhorar(nome)
	if not t.is_empty():
		_estado.text = tr("VILA_EM_OBRA").format({"tempo": formatar_tempo(ServicoTempo.restante(int(t["termina_em"])))})
	else:
		_estado.text = tr("PREDIO_DESC_" + nome.to_upper())
	_melhorar.disabled = not p["ok"]
	if p.has("ouro"):
		_melhorar.text = tr("VILA_MELHORAR").format({"ouro": p["ouro"], "tempo": formatar_tempo(_jog.duracao_timer(int(p["segundos"])))})
	else:
		_melhorar.text = tr("ERRO_" + str(p["erro"]).to_upper())
	_acao.visible = nome == "arena"
	_acao.text = tr("VILA_JUSTAR")

func mostrar_letreiro(texto: String) -> void:
	_letreiro.text = texto
	get_tree().create_timer(2.0).timeout.connect(func(): if _letreiro.text == texto: _letreiro.text = "")

## "45 s", "3:07", "1 h 05 min", "27 d 3 h" conforme o tamanho (formatos em textos.csv).
static func formatar_tempo(segundos: int) -> String:
	if segundos < 60:
		return TranslationServer.translate("TEMPO_SEGUNDOS").format({"s": segundos})
	if segundos < 3600:
		return TranslationServer.translate("TEMPO_MINUTOS").format({"m": segundos / 60, "s": "%02d" % (segundos % 60)})
	if segundos >= 2 * 86400:
		return TranslationServer.translate("TEMPO_DIAS").format({"d": segundos / 86400, "h": (segundos % 86400) / 3600})
	return TranslationServer.translate("TEMPO_HORAS").format({"h": segundos / 3600, "m": "%02d" % ((segundos % 3600) / 60)})
