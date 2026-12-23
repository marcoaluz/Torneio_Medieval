class_name TelaTorneios
extends PanelContainer
## Circuito PvE na arena da vila (Pacote 2.10 e 3.13): as regiões abertas
## (setas para trocar, com as estrelas da região), os torneios em cartões com
## liberação, progresso, estrelas e prêmio (o próximo a vencer em destaque) e
## os desafios especiais; escolhido um, a chave de rivais com o brasão, as
## estrelas de cada disputa e os botões Justar (manual) e Automático (3
## estrelas, nunca o campeão). Também há a justa livre (treino, sem
## recompensa). Campeão já vencido ganha o botão da revanche heroica (uma por
## dia). Justar e Revanche pedem a ficha do adversário a quem hospeda a tela (a
## vila); sem ninguém ouvindo, vão direto para a arena.

## A vila mostra a ficha do adversário e chama justar_direto ao lutar.
signal pedir_justa(torneio: String, indice: int)
## O mesmo para a revanche heroica (revanche_direto).
signal pedir_revanche(campeao: String)

var torneio := ""
## Região mostrada ("" = a atual do jogador).
var regiao := ""
var _jog: ServicoJogador
var _voltar: Button

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _faixa: HBoxContainer = $Coluna/Regiao
@onready var _anterior: Button = $Coluna/Regiao/Anterior
@onready var _proxima: Button = $Coluna/Regiao/Proxima
@onready var _nome_regiao: Label = $Coluna/Regiao/Meio/Nome
@onready var _estrelas_regiao: ProgressBar = $Coluna/Regiao/Meio/Estrelas
@onready var _rolagem: ScrollContainer = $Coluna/Rolagem
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _premio: HFlowContainer = $Coluna/Premio
@onready var _info: Label = $Coluna/Info
@onready var _livre: Button = $Coluna/Livre

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_voltar = Ui.botao("", "", "seta_esq", func(): torneio = ""; _info.text = ""; montar())
	_cab.esquerda.add_child(_voltar)
	_cab.fechar.connect(func(): visible = false)
	_anterior.pressed.connect(func(): _trocar_regiao(-1))
	_proxima.pressed.connect(func(): _trocar_regiao(1))
	_livre.pressed.connect(func(): (get_node("/root/Fluxo") as FluxoTelas).justa_livre())
	_jog.mudou.connect(func(_s): if visible: montar())

func abrir() -> void:
	torneio = ""
	regiao = _jog.estado["pve"]["regiao"]
	_info.text = ""
	visible = true
	montar()

## Abre a chave do torneio `t` e já pede a justa contra o rival `i`.
func mostrar_disputa(t: String, i: int) -> void:
	torneio = t
	regiao = _jog.regiao_do_torneio(t)
	montar()
	_justar(i)

func montar() -> void:
	Ui.limpar(_lista)
	Ui.limpar(_premio)
	_voltar.text = tr("PVE_VOLTAR")
	_livre.text = tr("PVE_JUSTA_LIVRE")
	_info.visible = _info.text != ""
	if regiao == "":
		regiao = _jog.estado["pve"]["regiao"]
	var abertas := _jog.regioes_liberadas()
	var na_regiao := torneio == ""
	_voltar.visible = not na_regiao
	_faixa.visible = na_regiao
	_livre.visible = na_regiao
	_premio.visible = not na_regiao
	_anterior.disabled = abertas.find(regiao) <= 0
	_proxima.disabled = abertas.find(regiao) >= abertas.size() - 1
	if na_regiao:
		_montar_regiao()
	else:
		_montar_chave()

func _montar_regiao() -> void:
	var dados := _jog.pve()
	_cab.titulo = tr("PVE_TITULO")
	_nome_regiao.text = tr("REGIAO_" + regiao.to_upper())
	var soma := 0
	var maximo := 0
	var destaque: Control = null
	for t: String in dados["regioes"][regiao]["torneios"]:
		var est := _estrelas(t)
		soma += est.x
		maximo += est.y
		var cartao := _cartao_torneio(t, destaque == null)
		_lista.add_child(cartao)
		if cartao.theme_type_variation == &"CartaoDestaque":
			destaque = cartao
	_estrelas_regiao.max_value = maxi(maximo, 1)
	_estrelas_regiao.value = soma
	(_estrelas_regiao.get_node("Texto") as Label).text = "%d/%d" % [soma, maximo]
	if destaque:
		_rolagem.ensure_control_visible.call_deferred(destaque)

## Cartão de um torneio. `pode_destacar`: o primeiro aberto e ainda não vencido
## da região é o próximo passo do jogador e fica em destaque.
func _cartao_torneio(t: String, pode_destacar: bool) -> PanelContainer:
	var def: Dictionary = _jog.pve()["torneios"][t]
	var p := _jog.progresso_torneio(t)
	var liberado := _jog.torneio_liberado(t)
	var proximo: bool = pode_destacar and liberado and not p["concluido"] and not p["falhou"] and not def.get("opcional", false)
	var c := Ui.cartao("Apagado" if not liberado else ("Destaque" if proximo else ""))
	c.name = t
	var l := Ui.linha(12)
	c.add_child(l)
	var est := _estrelas(t)
	var raridade := "vazio" if not liberado else ("lendario" if est.x == est.y else ("incomum" if p["concluido"] else "comum"))
	l.add_child(Ui.quadro(ArteUi.textura("icone_" + ("cadeado" if not liberado else ("taca" if p["concluido"] else "lancas"))), raridade, 64))
	var v := Ui.coluna(4)
	l.add_child(v)
	var topo := Ui.linha(8)
	v.add_child(topo)
	topo.add_child(Ui.rotulo(tr("TORNEIO_" + t.to_upper()), "Destaque" if proximo else ("Suave" if not liberado else ""), false))
	if def.get("opcional", false):
		topo.add_child(Ui.selo(tr("PVE_OPCIONAL")))
	var chips := Ui.linha(6)
	v.add_child(chips)
	if not liberado:
		chips.add_child(Ui.rotulo(_motivo_bloqueio(t), "Suave"))
		return c
	chips.add_child(Ui.chip("estrela", "%d/%d" % [est.x, est.y]))
	if p["falhou"]:
		chips.add_child(Ui.chip("", tr("PVE_CHANCE_PERDIDA"), "Erro"))
	elif p["concluido"]:
		chips.add_child(Ui.chip("certo", tr("PVE_CONCLUIDO"), "Certo"))
	else:
		chips.add_child(Ui.chip("lancas", "%d/%d" % [int(p["proxima"]), (def["rivais"] as Array).size()]))
		chips.add_child(Ui.chip("ouro", "+%d" % int(def["recompensa"]["ouro"])))
		chips.add_child(Ui.chip("xp", "+%d" % int(def["recompensa"]["xp"])))
	var b := Ui.botao(tr("PVE_ENTRAR") if proximo else tr("PVE_VER"), "BotaoVerde" if proximo else "", "", func(): torneio = t; _info.text = ""; montar())
	b.custom_minimum_size.x = 120
	l.add_child(b)
	return c

func _motivo_bloqueio(t: String) -> String:
	var def: Dictionary = _jog.pve()["torneios"][t]
	var nivel_min := int(def["nivel_minimo"])
	var renome_min := int(def.get("renome_minimo", 0))
	if int(_jog.cavaleiro()["nivel"]) < nivel_min:
		return tr("PVE_BLOQUEADO").format({"nivel": nivel_min})
	if _jog.renome() < renome_min:
		return tr("PVE_CONVITE").format({"renome": renome_min})
	return tr("PVE_BLOQUEADO_ANTERIOR")

func _montar_chave() -> void:
	var dados := _jog.pve()
	var t: Dictionary = dados["torneios"][torneio]
	var p := _jog.progresso_torneio(torneio)
	_cab.titulo = tr("TORNEIO_" + torneio.to_upper())
	var destaque: Control = null
	for i in (t["rivais"] as Array).size():
		var rid: String = t["rivais"][i]
		var r: Dictionary = dados["rivais"][rid]
		var aberto: bool = _jog.pode_disputar(torneio, i)["ok"]
		var e := int(p["estrelas"].get(str(i), 0))
		var proximo := aberto and e == 0 and destaque == null
		var c := Ui.cartao("Apagado" if not aberto and e == 0 else ("Destaque" if proximo else ""))
		c.name = "Rival%d" % i
		_lista.add_child(c)
		if proximo:
			destaque = c
		var linha := Ui.linha(10)
		c.add_child(linha)
		linha.add_child(_brasao_do_rival(r))
		var v := Ui.coluna(4)
		linha.add_child(v)
		var topo := Ui.linha(8)
		v.add_child(topo)
		topo.add_child(Ui.rotulo(tr("RIVAL_" + rid.to_upper()), "Destaque" if proximo else ("Suave" if not aberto and e == 0 else ""), false))
		if r.get("campeao", false):
			topo.add_child(Ui.icone("coroa"))
		elif r.get("nemesis", false):
			topo.add_child(Ui.selo(tr("PVE_NEMESIS_CURTO")))
		v.add_child(Ui.estrelas(e))
		var idx := i
		if _jog.pode_automatico(torneio, i)["ok"]:
			linha.add_child(Ui.botao(tr("PVE_AUTOMATICO"), "", "", func(): automatico(idx)))
		if r.get("campeao", false) and _jog.trofeus().any(func(tf): return tf["campeao"] == rid):
			var pr := _jog.pode_revanche(rid)
			var rev := Ui.botao(tr("TROFEU_REVANCHE") if pr["ok"] else tr("TROFEU_REVANCHE_AMANHA"), "BotaoOuro", "", func(): revanche(rid))
			rev.name = "Revanche"
			rev.disabled = not pr["ok"]
			linha.add_child(rev)
		var justar := Ui.botao(tr("VILA_JUSTAR"), "BotaoVerde" if proximo or e > 0 else "", "", func(): _justar(idx))
		justar.name = "Justar"
		justar.custom_minimum_size.x = 120
		justar.disabled = not aberto
		linha.add_child(justar)
	_premio.add_child(Ui.rotulo(tr("PVE_PREMIO"), "Suave", false))
	_premio.add_child(Ui.chip("ouro", "+%d" % int(t["recompensa"]["ouro"])))
	_premio.add_child(Ui.chip("xp", "+%d" % int(t["recompensa"]["xp"])))
	for d: String in _jog.desafios_do_torneio(torneio):
		_premio.add_child(Ui.chip("raio", tr("DESAFIO_" + d.to_upper()), "Destaque"))
	if destaque:
		_rolagem.ensure_control_visible.call_deferred(destaque)

func _brasao_do_rival(r: Dictionary) -> Control:
	var b: Dictionary = GeradorBrasao.opcoes().get("rivais", {}).get(r.get("brasao", ""), {})
	var q := Ui.quadro(null, "vazio", 64)
	if not b.is_empty():
		q.add_child(Ui.imagem(GeradorBrasao.textura(b, Vector2i(36, 46)), 50))
	else:
		q.add_child(Ui.icone("lancas", 44))
	return q

func _trocar_regiao(passo: int) -> void:
	var abertas := _jog.regioes_liberadas()
	regiao = abertas[clampi(abertas.find(regiao) + passo, 0, abertas.size() - 1)]
	montar()

## Justar: a ficha do adversário antes (pela vila); sem vila, direto.
func _justar(indice: int) -> void:
	if pedir_justa.get_connections().is_empty():
		justar_direto(indice)
	else:
		pedir_justa.emit(torneio, indice)

## Abre a arena (com o servidor ligado, pede a semente antes; sem rede, avisa).
func justar_direto(indice: int) -> void:
	_responder(await (get_node("/root/Fluxo") as FluxoTelas).justar(torneio, indice))

## Revanche heroica contra o campeão (a ficha antes, pela vila).
func revanche(campeao: String) -> void:
	if pedir_revanche.get_connections().is_empty():
		revanche_direto(campeao)
	else:
		pedir_revanche.emit(campeao)

func revanche_direto(campeao: String) -> void:
	_responder(await (get_node("/root/Fluxo") as FluxoTelas).justar_revanche(campeao))

func _responder(r: Dictionary) -> void:
	if not r["ok"]:
		_dizer(tr("ERRO_" + str(r["erro"]).to_upper()), "Erro")

func _dizer(texto: String, variacao := "Destaque") -> void:
	_info.text = texto
	_info.theme_type_variation = variacao
	_info.visible = true

## Disputa no automático (mesma regra, IA de precisão média pelo jogador).
## Com o servidor ligado, ele sorteia a semente e decide; aqui só mostra.
func automatico(indice: int) -> void:
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	var r: Dictionary
	if nuvem and nuvem.usa_acao():
		r = await nuvem.chamar("disputa_automatica", [torneio, indice])
	else:
		r = _jog.disputa_automatica(torneio, indice, randi())
	if not r["ok"]:
		_responder(r)
	elif r["venceu"]:
		_dizer(tr("PVE_AUTO_VENCEU").format({"estrelas": r["estrelas"], "ouro": r["ouro"], "xp": r["xp"]}), "Certo")
	else:
		_dizer(tr("PVE_AUTO_PERDEU"), "Erro")

## (estrelas ganhas, máximo) de um torneio.
func _estrelas(t: String) -> Vector2i:
	var p := _jog.progresso_torneio(t)
	var soma := 0
	for k: String in p["estrelas"]:
		soma += int(p["estrelas"][k])
	return Vector2i(soma, (_jog.pve()["torneios"][t]["rivais"] as Array).size() * 3)
