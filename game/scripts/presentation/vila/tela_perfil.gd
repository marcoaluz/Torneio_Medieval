class_name TelaPerfil
extends PanelContainer
## Perfil do jogador, aberto pela casa senhorial. À esquerda o retrato (o
## personagem vestido como está, respirando, no fundo do salão da casa), o
## brasão, nome, casa e título; à direita nível com a barra de experiência,
## liga, renome, ordem e as estatísticas de justa (disputadas, vitórias,
## derrotas, taxa, maior sequência) em cartões. Embaixo, o que já existia no
## painel da casa: o nível dela e melhorar (ouro, tempo, em obra). Só lê do
## serviço Jogador (renome, liga, metas, `estatisticas()`); a melhoria passa
## pelos mesmos comandos de antes. A aba Troféus é a estante da casa: um
## lugar por campeão do circuito (vazio até vencê-lo); tocar num troféu mostra
## quando foi vencido, as revanches, a peça dele (usar ou tirar) e a revanche
## heroica do dia (pedida a quem hospeda a tela, que abre a ficha).

signal melhorar_pedido(resultado: Dictionary)
## O retrato do topo da vila abre este perfil; daqui, o botão abre os Equipamentos.
signal abrir_equipamentos
## Revanche heroica pedida na estante de troféus.
signal pedir_revanche(campeao: String)

const PREDIO := "casa_senhorial"
var _jog: ServicoJogador
var _retrato: CamadasPersonagem
var _chave := ""
## "estatisticas" ou "trofeus" (a estante).
var aba := "estatisticas"
## Campeão escolhido na estante ("" = nenhum).
var trofeu := ""

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _abas: HBoxContainer = $Coluna/Corpo/Direita/Abas
@onready var _rolagem: ScrollContainer = $Coluna/Corpo/Direita/Rolagem
@onready var _palco: Control = $Coluna/Corpo/Esquerda/Palco
@onready var _bandeira: TextureRect = $Coluna/Corpo/Esquerda/Palco/Bandeira
@onready var _brasao: TextureRect = $Coluna/Corpo/Esquerda/Identidade/Brasao
@onready var _nome: Label = $Coluna/Corpo/Esquerda/Identidade/Textos/Nome
@onready var _casa: Label = $Coluna/Corpo/Esquerda/Identidade/Textos/Casa
@onready var _titulo_atual: Label = $Coluna/Corpo/Esquerda/Titulo
@onready var _direita: VBoxContainer = $Coluna/Corpo/Direita/Rolagem/Lista
@onready var _casa_nivel: Label = $Coluna/Rodape/CasaNivel
@onready var _melhorar: Button = $Coluna/Rodape/Melhorar
@onready var _equipamentos: Button = $Coluna/Rodape/Equipamentos
@onready var _aviso: Label = $Coluna/Aviso

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(fechar)
	_cab.recursos(["ouro"])
	_equipamentos.text = tr("EQUIP_TITULO")
	_equipamentos.pressed.connect(func(): abrir_equipamentos.emit())
	_melhorar.pressed.connect(_ao_melhorar)
	_retrato = CamadasPersonagem.new()
	_retrato.name = "Retrato"
	_retrato.tamanho = "equipamentos"
	_palco.add_child(_retrato)
	_retrato.position = Vector2(_palco.custom_minimum_size.x * 0.5, _palco.custom_minimum_size.y - 2)
	_retrato.tocar("respirar")
	_jog.mudou.connect(func(_s): if visible: atualizar())

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _equipamentos != null:
		_equipamentos.text = tr("EQUIP_TITULO")
		if visible:
			_chave = ""
			atualizar()

func abrir() -> void:
	visible = true
	aba = "estatisticas"
	trofeu = ""
	_aviso.text = ""
	_aviso.visible = false
	_chave = ""
	atualizar()

func fechar() -> void:
	visible = false

func _process(_delta: float) -> void:
	if visible:
		_atualizar_obra()

## Refaz o que mudou (o retrato e os cartões só quando os dados mudam).
func atualizar() -> void:
	var cav := _jog.cavaleiro()
	var est := _jog.estatisticas()
	var chave := "%s|%s|%s|%s|%s|%s|%s" % [JSON.stringify(cav, "", true), JSON.stringify(est, "", true), _jog.renome(),
		JSON.stringify(_jog.liga_atual(), "", true), JSON.stringify(_jog.visual_das_pecas(), "", true), _jog.titulo(),
		TranslationServer.get_locale()] + "|%s|%s|%s" % [aba, trofeu, JSON.stringify(_jog.trofeus(), "", true)]
	if chave != _chave:
		_chave = chave
		_montar_identidade(cav)
		_montar_direita(cav, est)
	_atualizar_obra()

func _montar_identidade(cav: Dictionary) -> void:
	AparenciaJogador.vestir_camadas(_retrato, _jog)
	_retrato.tocar("respirar", true)
	_cab.titulo = tr("PERFIL_TITULO_TELA")
	_bandeira.texture = GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(66, 86), true)
	_brasao.texture = GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(36, 46))
	_nome.text = cav["nome"] if cav["nome"] != "" else "—"
	_casa.text = str(_jog.casa()["nome"])  # já vem como "Casa de ..."
	var t := _jog.titulo()
	_titulo_atual.text = tr("TITULO_" + t.to_upper()) if t != "" else tr("PERFIL_SEM_TITULO")
	_titulo_atual.theme_type_variation = "Destaque" if t != "" else "Suave"

func _montar_direita(cav: Dictionary, est: Dictionary) -> void:
	Ui.limpar(_direita)
	Ui.abas(_abas, [["estatisticas", tr("PERFIL_ABA_ESTATISTICAS")], ["trofeus", tr("PERFIL_ABA_TROFEUS").format({"n": _jog.trofeus().size()})]],
		aba, func(a): aba = a; trofeu = ""; atualizar())
	if aba == "trofeus":
		_montar_estante()
		return
	# Nível e experiência.
	var tabela: Array = Balanceamento.ler("progressao")["xp_por_nivel"]
	var nivel := int(cav["nivel"])
	var topo := Ui.linha(10)
	_direita.add_child(topo)
	var lbl_nivel := Ui.rotulo(tr("PERFIL_NIVEL").format({"nivel": nivel}), "Titulo", false)
	topo.add_child(lbl_nivel)
	if nivel >= tabela.size():
		topo.add_child(Ui.barra(1, 1, tr("PERFIL_NIVEL_MAXIMO"), "", 30))
	else:
		var base := int(tabela[nivel - 1]) if nivel > 1 else 0
		var total := maxi(int(tabela[nivel]) - base, 1)
		var tem := clampi(int(cav["xp"]) - base, 0, total)
		topo.add_child(Ui.barra(tem, total, tr("PERFIL_XP_BARRA").format({"xp": tem, "total": total, "nivel": nivel + 1}), "BarraAzul", 30))
	# Liga, renome e ordem.
	var lg := _jog.liga_atual()
	_par("taca", tr("PERFIL_LIGA_ROTULO"), tr("PERFIL_LIGA_VALOR").format({"liga": tr("LIGA_" + str(lg["nome"]).to_upper()),
		"divisao": lg["divisao"], "pontos": lg["pontos"]}))
	var f := _jog.faixa_renome()
	_par("renome", tr("PERFIL_RENOME_ROTULO"), tr("PERFIL_RENOME_VALOR").format({"renome": _jog.renome(), "faixa": tr("FAIXA_" + str(f["nome"]).to_upper())}))
	var ordem := _jog.ordem()
	_par("ordem", tr("PERFIL_ORDEM_ROTULO"), str(ordem["nome"]) if not ordem.is_empty() else tr("PERFIL_SEM_ORDEM"))
	# Estatísticas de justa em cartões.
	var grade := GridContainer.new()
	grade.columns = 3
	grade.add_theme_constant_override("h_separation", 6)
	grade.add_theme_constant_override("v_separation", 6)
	_direita.add_child(grade)
	var taxa := "—" if int(est["taxa"]) < 0 else "%d%%" % int(est["taxa"])
	for par: Array in [["disputadas", str(est["disputadas"])], ["vitorias", str(est["vitorias"])], ["derrotas", str(est["derrotas"])],
			["taxa", taxa], ["maior_sequencia", str(est["maior_sequencia"])], ["derrubadas", str(est["derrubadas"])]]:
		grade.add_child(_cartao(par[0], par[1]))

## Estante de troféus: uma prateleira por fileira, um lugar por campeão do
## circuito (na ordem das regiões); vencido mostra o brasão dele, ainda não
## vencido fica escuro com "?". Embaixo, o troféu escolhido.
func _montar_estante() -> void:
	var meus := {}
	for t: Dictionary in _jog.trofeus():
		meus[t["campeao"]] = t
	if meus.is_empty():
		_direita.add_child(Ui.rotulo(tr("TROFEUS_VAZIO"), "Suave"))
	var campeoes := _jog.campeoes()
	var por_fileira := 7
	var estante := VBoxContainer.new()
	estante.name = "Estante"
	estante.add_theme_constant_override("separation", 0)
	_direita.add_child(estante)
	for i in range(0, campeoes.size(), por_fileira):
		var fileira := HBoxContainer.new()
		fileira.add_theme_constant_override("separation", 6)
		estante.add_child(fileira)
		for c: String in campeoes.slice(i, i + por_fileira):
			fileira.add_child(_lugar(c, meus.get(c, {})))
		var tabua := ColorRect.new()
		tabua.color = Color("8a5d3a")
		tabua.custom_minimum_size = Vector2(0, 8)
		estante.add_child(tabua)
	if trofeu != "" and meus.has(trofeu):
		_montar_trofeu(meus[trofeu])
	elif not meus.is_empty():
		_direita.add_child(Ui.rotulo(tr("TROFEUS_TOQUE"), "Suave"))

## Lugar da estante: botão de 76×76 com o brasão do campeão (ou "?").
func _lugar(campeao: String, t: Dictionary) -> Button:
	if t.is_empty():
		var vazio := Ui.quadro_toque(ArteUi.textura("icone_taca"), "vazio", 72)
		vazio.name = campeao
		(vazio.get_child(0) as CanvasItem).modulate = Color(0, 0, 0, 0.45)
		vazio.disabled = true
		return vazio
	var rv := _jog.rival_para_justa(campeao)
	var b := Ui.quadro_toque(GeradorBrasao.textura(rv["brasao"], Vector2i(36, 46)), "lendario", 72, trofeu == campeao)
	b.name = campeao
	b.tooltip_text = tr(rv["nome_chave"])
	b.pressed.connect(func(): trofeu = campeao; atualizar())
	return b

## Troféu escolhido: nome e alcunha, onde foi vencido, revanches, a peça e a revanche do dia.
func _montar_trofeu(t: Dictionary) -> void:
	var c: String = t["campeao"]
	var rv := _jog.rival_para_justa(c)
	var cartao := Ui.cartao("Destaque")
	cartao.name = "Trofeu"
	_direita.add_child(cartao)
	_rolagem.ensure_control_visible.call_deferred(cartao)
	var caixa := Ui.coluna(2)
	cartao.add_child(caixa)
	var nome := tr(rv["nome_chave"])
	if str(rv.get("alcunha", "")) != "":
		nome += ", " + tr(rv["alcunha"])
	caixa.add_child(Ui.rotulo(nome, "Destaque"))
	caixa.add_child(Ui.rotulo(tr("TROFEU_VENCIDO_EM").format({"torneio": tr("TORNEIO_" + str(t["torneio"]).to_upper())}) + "  ·  " +
		tr("TROFEU_REVANCHES").format({"n": int(t["revanches"])}), "Suave"))
	var peca := str(t["peca"])
	var defs: Dictionary = Balanceamento.ler("itens")["pecas_trofeu"]
	var botoes := Ui.linha(8)
	if peca != "" and defs.has(peca):
		var espaco := str(defs[peca]["espaco"])
		caixa.add_child(Ui.rotulo(tr("TROFEU_PECA").format({"nome": tr("ITEM_" + peca.to_upper()), "espaco": tr("ESPACO_" + espaco.to_upper())})))
		var em_uso := _jog.peca_trofeu_em_uso(espaco) == peca
		var usar := Ui.botao(tr("TROFEU_TIRAR") if em_uso else tr("TROFEU_USAR"), "" if em_uso else "BotaoVerde")
		usar.name = "UsarPeca"
		usar.pressed.connect(func():
			var r := _jog.usar_peca_trofeu(espaco, "" if em_uso else peca)
			_aviso.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
			_aviso.visible = _aviso.text != ""
			_chave = ""
			atualizar())
		botoes.add_child(usar)
	var p := _jog.pode_revanche(c)
	var rev := Ui.botao(tr("TROFEU_REVANCHE") if p["ok"] else tr("TROFEU_REVANCHE_AMANHA"), "BotaoOuro", "lancas", func(): pedir_revanche.emit(c))
	rev.name = "Revanche"
	rev.disabled = not p["ok"]
	botoes.add_child(rev)
	caixa.add_child(botoes)

## Cartão de estatística: número grande e o nome embaixo.
func _cartao(id: String, valor: String) -> PanelContainer:
	var c := Ui.cartao()
	c.name = id
	c.custom_minimum_size = Vector2(150, 0)
	# Mais baixo que o cartão comum: as duas fileiras cabem sem rolar.
	var caixa := get_theme_stylebox("panel", "Cartao").duplicate() as StyleBox
	caixa.content_margin_top = 1
	caixa.content_margin_bottom = 4
	c.add_theme_stylebox_override("panel", caixa)
	var col := Ui.coluna(-8)
	c.add_child(col)
	var v := Ui.rotulo(valor, "Titulo", false)
	v.name = "Valor"
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(v)
	var n := Ui.rotulo(tr("PERFIL_STAT_" + id.to_upper()), "Suave", false)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	return c

func _par(nome_icone: String, rotulo: String, valor: String) -> void:
	var l := Ui.linha(8)
	l.add_child(Ui.icone(nome_icone))
	var r := Ui.rotulo(rotulo, "Suave", false)
	r.custom_minimum_size.x = 90
	l.add_child(r)
	l.add_child(Ui.rotulo(valor))
	_direita.add_child(l)

# ---------------------------------------------- melhoria da casa (como antes)

func _atualizar_obra() -> void:
	_casa_nivel.text = tr("VILA_NIVEL").format({"nivel": _jog.predio_nivel(PREDIO), "teto": _jog.teto_predio(PREDIO)})
	var t := _jog.timer_do_predio(PREDIO, "melhoria")
	var p := _jog.pode_melhorar(PREDIO)
	if not t.is_empty():
		_casa_nivel.text += " · " + tr("VILA_EM_OBRA").format({"tempo": Vila.formatar_tempo(ServicoTempo.restante(int(t["termina_em"])))})
	_melhorar.disabled = not p["ok"]
	if p.has("ouro"):
		_melhorar.text = tr("VILA_MELHORAR").format({"ouro": p["ouro"], "tempo": Vila.formatar_tempo(_jog.duracao_timer(int(p["segundos"])))})
	else:
		_melhorar.text = tr("ERRO_" + str(p["erro"]).to_upper())

func _ao_melhorar() -> void:
	var r := _jog.melhorar_predio(PREDIO)
	_aviso.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	_aviso.visible = _aviso.text != ""
	melhorar_pedido.emit(r)
	atualizar()
