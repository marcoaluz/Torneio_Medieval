class_name TelaForja
extends PanelContainer
## Armeiro e ferreiro (Pacote 3.15, GDD Forja). Armeiro: abas Criar (peças
## dos projetos, com a receita), Melhorar (+1 a +10, chance e custo; teto pelo
## nível do armeiro) e Equipamentos (abre a tela de equipamentos, onde fica o
## conserto). Ferreiro: a bancada (cena) com a peça escolhida lado a lado,
## no estágio de dano de agora e como fica depois do conserto (arte _d1.._d3),
## e as abas Consertar (peças gastas e a fila de conserto, a mesma do armeiro
## e de Equipamentos) e Fundir (sucata em ferro e ferro em aço). Embaixo, a
## oficina: o martelo bate enquanto há peça na forja (ou lingote no forno) e
## "Pegar" recolhe o que ficou pronto. Tudo pelo serviço Jogador.
## Som (GDD A vila > Som dos prédios): sem som contínuo (nada de fole nem de
## martelo em laço; o martelo da oficina bate só no desenho). Uma martelada na
## bigorna soa quando o jogador toca no ferreiro (a bancada ou a bigorna) e
## quando uma peça ou lingote fica pronto com a tela aberta.

signal abrir_equipamentos

var predio := "armeiro"
var aba := "criar"
var _jog: ServicoJogador
var _martelo: Tween
var _agora_id := ""
var _pronto_visto := {}  ## id do timer -> já estava pronto na última conferência
var _acumulado := 0.0
var selecionada := ""  ## peça na bancada do ferreiro (id do item)

const FUNDO_FERREIRO := "res://game/art/sprites/ferreiro/fundo.png"

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _abas: HBoxContainer = $Coluna/Abas
@onready var _materiais: HFlowContainer = $Coluna/Materiais
@onready var _lista: VBoxContainer = $Coluna/Corpo/Rolagem/Lista
@onready var _cena: VBoxContainer = $Coluna/Corpo/Cena
@onready var _antes: VistaPeca = $Coluna/Corpo/Cena/Palco/Antes
@onready var _depois: VistaPeca = $Coluna/Corpo/Cena/Palco/Depois
@onready var _rotulo_antes: Label = $Coluna/Corpo/Cena/Palco/RotuloAntes
@onready var _rotulo_depois: Label = $Coluna/Corpo/Cena/Palco/RotuloDepois
@onready var _peca: Label = $Coluna/Corpo/Cena/Palco/Peca
@onready var _consertar: Button = $Coluna/Corpo/Cena/Consertar
@onready var _bigorna: Control = $Coluna/Oficina/Linha/Bigorna
@onready var _status: Label = $Coluna/Oficina/Linha/Texto/Status
@onready var _barra: ProgressBar = $Coluna/Oficina/Linha/Texto/Tempo
@onready var _pegar: Button = $Coluna/Oficina/Linha/Pegar
@onready var _agora: Button = $Coluna/Oficina/Linha/Agora
@onready var _anuncio_b: Button = $Coluna/Oficina/Linha/Anuncio
@onready var _mensagem: Label = $Coluna/Mensagem
var _melhorar_predio: Button

const FAISCAS := preload("res://game/scenes/arena/efeitos/faiscas.tscn")

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_pegar.text = tr("FORJA_PEGAR")
	_cab.fechar.connect(func(): visible = false)
	_melhorar_predio = Ui.botao("", "", "mais", func(): _mostrar(_jog.melhorar_predio(predio)))
	_melhorar_predio.name = "MelhorarPredio"
	# Fechada por qualquer caminho, o martelo para (e com ele o som, skill som).
	visibility_changed.connect(func(): if not visible: _parar_martelo())
	_pegar.pressed.connect(_pegar_pronto)
	_agora.pressed.connect(func(): _mostrar(_jog.pular_com_gemas(_agora_id)))  # 3.18
	# Cortar 30 min com anúncio (3.19; opcional).
	_anuncio_b.pressed.connect(func():
		var an := get_node_or_null("/root/Anuncios") as ServicoAnuncios
		if an:
			_mostrar(await an.assistir("cortar_timer", _agora_id)))
	_consertar.pressed.connect(_ao_consertar)
	if ResourceLoader.exists(FUNDO_FERREIRO):
		($Coluna/Corpo/Cena/Palco/Fundo as TextureRect).texture = load(FUNDO_FERREIRO)
	_jog.mudou.connect(func(_s): if visible: montar())
	# Tocar no ferreiro (a bancada) ou na bigorna: uma martelada.
	($Coluna/Corpo/Cena/Palco as Control).mouse_filter = Control.MOUSE_FILTER_STOP
	($Coluna/Corpo/Cena/Palco as Control).gui_input.connect(_ao_tocar_ferreiro)
	_bigorna.mouse_filter = Control.MOUSE_FILTER_STOP
	_bigorna.gui_input.connect(_ao_tocar_ferreiro)

## Abre no prédio ("armeiro" ou "ferreiro").
func abrir(nome: String) -> void:
	predio = nome
	aba = "criar" if nome == "armeiro" else "consertar"
	_cena.visible = nome == "ferreiro"
	selecionada = ""
	_mensagem.text = ""
	_pronto_visto.clear()
	visible = true
	montar()

func _process(delta: float) -> void:
	if not visible:
		return
	_mensagem.visible = _mensagem.text != ""  # só ocupa lugar quando há o que dizer
	_acumulado += delta
	if _acumulado >= 1.0:
		_acumulado = 0.0
		_montar_oficina()

func montar() -> void:
	_cab.titulo = tr("FORJA_TITULO_" + predio.to_upper())
	var abas: Array = ["criar", "melhorar", "equipamentos"] if predio == "armeiro" else ["consertar", "fundir"]
	Ui.abas(_abas, abas.map(func(a): return [a, tr("FORJA_ABA_" + a.to_upper())]), aba, func(a):
		if a == "equipamentos":
			visible = false
			_parar_martelo()
			abrir_equipamentos.emit()
			return
		aba = a
		montar())
	_montar_materiais()
	Ui.limpar(_lista)
	match aba:
		"criar": _montar_criar()
		"melhorar": _montar_melhorar()
		"fundir": _montar_fundir()
		"consertar": _montar_consertar()
	_cena.visible = predio == "ferreiro" and aba == "consertar"
	if _cena.visible:
		_montar_bancada()
	_montar_predio()
	_montar_oficina()

## Nível do prédio e o botão de melhorar, à esquerda do título.
func _montar_predio() -> void:
	if _melhorar_predio.get_parent() == null:
		_cab.esquerda.add_child(Ui.chip("martelo", "-"))
		_cab.esquerda.add_child(_melhorar_predio)
	(_cab.esquerda.get_child(0).find_child("Texto", true, false) as Label).text = tr("FORJA_NIVEL_PREDIO").format({"n": _jog.predio_nivel(predio)})
	var p := _jog.pode_melhorar(predio)
	_melhorar_predio.visible = p.has("ouro") or not _jog.timer_do_predio(predio, "melhoria").is_empty()
	_melhorar_predio.disabled = not p["ok"]
	_melhorar_predio.text = tr("FORJA_MELHORAR_PREDIO").format({"ouro": int(p["ouro"])}) if p.has("ouro") else tr("ERRO_" + str(p["erro"]).to_upper())

## O que o jogador tem: ouro e materiais, em etiquetas.
func _montar_materiais() -> void:
	Ui.limpar(_materiais)
	_materiais.add_child(Ui.chip("ouro", str(_jog.ouro())))
	var mats := _jog.materiais()
	for m: String in ["fragmentos", "sucata", "lingote_ferro", "lingote_aco", "couro", "tecido_nobre", "ornamento"]:
		if int(mats.get(m, 0)) > 0 or m in ["sucata", "lingote_ferro"]:
			var c := Ui.chip(Ui.ICONES[m], str(int(mats.get(m, 0))))
			c.tooltip_text = tr("MATERIAL_" + m.to_upper())
			_materiais.add_child(c)

func _tenho() -> Dictionary:
	var t := _jog.materiais()
	t["ouro"] = _jog.ouro()
	return t

func _chip_tempo(segundos: int) -> PanelContainer:
	return Ui.chip("relogio", Vila.formatar_tempo(segundos))

## Cartão de uma peça: quadro com o ícone, coluna de texto e o botão.
func _cartao_peca(modelo: String, nivel: int, titulo: String, botao: Button) -> VBoxContainer:
	var raridade: String = Balanceamento.ler("itens")["modelos"][modelo]["raridade"]
	var c := Ui.cartao()
	var l := Ui.linha(12)
	c.add_child(l)
	var q := Ui.quadro(ArteUi.icone_item(modelo), raridade, 68)
	l.add_child(q)
	var v := Ui.coluna(4)
	l.add_child(v)
	var nome := Ui.rotulo(titulo + (" +%d" % nivel if nivel > 0 else ""))
	nome.add_theme_color_override("font_color", Ui.CORES_RARIDADE.get(raridade, Color.WHITE))
	v.add_child(nome)
	if botao:
		botao.custom_minimum_size.x = 130
		l.add_child(botao)
	_lista.add_child(c)
	return v

func _montar_criar() -> void:
	var projetos := _jog.projetos()
	if projetos.is_empty():
		_lista.add_child(Ui.vazio(tr("FORJA_SEM_PROJETOS"), "projeto"))
		return
	for conj: String in projetos:
		_lista.add_child(Ui.secao(tr("FORJA_PROJETO").format({"conjunto": tr("CONJUNTO_" + conj.to_upper())}), "projeto"))
		for m: String in _jog.pecas_do_projeto(conj):
			var rec := _jog.receita(m)
			var pf := _jog.pode_forjar(m)
			if pf["erro"] == "material_insuficiente":
				_jog.disparar_oferta("projeto_sem_material")
			var b := Ui.botao(tr("FORJA_FORJAR"), "BotaoVerde", "", func(): _mostrar(_jog.forjar(m)))
			b.disabled = not pf["ok"]
			b.tooltip_text = "" if pf["ok"] else tr("ERRO_" + str(pf["erro"]).to_upper())
			var v := _cartao_peca(m, 0, tr("ITEM_" + m.to_upper()), b)
			var custo: Dictionary = (rec["materiais"] as Dictionary).duplicate()
			custo["ouro"] = rec["ouro"]
			var f := Ui.custo(custo, _tenho())
			f.add_child(_chip_tempo(_jog.duracao_timer(int(rec["segundos"]))))
			v.add_child(f)

func _montar_melhorar() -> void:
	var itens := _jog.itens()
	# Equipadas primeiro.
	var equip: Array = _jog.estado["equipamento"].values()
	itens.sort_custom(func(a, b): return equip.has(a["id"]) and not equip.has(b["id"]))
	var pct := int(_jog.cfg_forja()["bonus_status_por_nivel_pct"])
	for it: Dictionary in itens:
		var c := _jog.custo_melhoria(it["id"])
		var id: String = it["id"]
		var b := Ui.botao(tr("FORJA_ABA_MELHORAR"), "BotaoVerde", "", func(): melhorar(id))
		b.disabled = not _jog.pode_melhorar_peca(id)["ok"]
		var maximo: bool = c["maximo"]
		var no_teto: bool = not maximo and int(c["nivel"]) >= int(c["teto"])
		var v := _cartao_peca(it["modelo"], int(c["nivel"]), tr("ITEM_" + str(it["modelo"]).to_upper()), null if maximo or no_teto else b)
		if equip.has(id):
			(v.get_child(0) as Label).text += "  · " + tr("FORJA_EM_USO")
		if maximo:
			v.add_child(Ui.rotulo(tr("FORJA_MAX_CURTO"), "Certo"))
			continue
		if no_teto:
			v.add_child(Ui.rotulo(tr("FORJA_TETO_CURTO").format({"teto": c["teto"]}), "Suave"))
			continue
		# O que ganha com mais um nível, a chance e o custo.
		var base: Dictionary = it.get("status", Balanceamento.ler("itens")["modelos"][it["modelo"]]["status"])
		var ganho := Ui.status(RegraForja.status_com_nivel(base, int(c["nivel"]) + 1, pct), _jog.status_do_item(id), true)
		var chance := int(c["chance"])
		ganho.add_child(Ui.chip("alvo", tr("FORJA_CHANCE").format({"n": chance}), "" if chance >= 100 else ("Destaque" if chance >= 60 else "Erro")))
		v.add_child(ganho)
		v.add_child(Ui.custo({"ouro": c["ouro"], "fragmentos": c["fragmentos"], "lingote_ferro": c["lingotes"]}, _tenho()))

func _montar_fundir() -> void:
	var f := _jog.cfg_forja()
	for produto: String in ["lingote_ferro", "lingote_aco"]:
		var ferro := produto == "lingote_ferro"
		var origem := "sucata" if ferro else "lingote_ferro"
		var por := int(f["lingote_por_sucata"] if ferro else f["aco_por_ferro"])
		var maximo := _jog.maximo_fundir(produto)
		var c := Ui.cartao()
		c.name = produto
		_lista.add_child(c)
		var v := Ui.coluna(6)
		c.add_child(v)
		var topo := Ui.linha(8)
		v.add_child(topo)
		topo.add_child(Ui.chip(Ui.ICONES[origem], str(por)))
		topo.add_child(Ui.icone("seta", 24))
		topo.add_child(Ui.chip(Ui.ICONES[produto], "1"))
		topo.add_child(_chip_tempo(_jog.duracao_timer(int(f["fundir_segundos_por_lingote"]))))
		v.add_child(Ui.rotulo(tr("FORJA_FUNDIR_TITULO_" + ("FERRO" if ferro else "ACO")), "Suave"))
		var qtds: Array[int] = [1, 5]
		if maximo > 5:
			qtds.append(maximo)
		var botoes := Ui.linha(6)
		v.add_child(botoes)
		for qtd: int in qtds:
			var b := Ui.botao(tr("FORJA_FUNDIR_QTD").format({"n": qtd}), "BotaoVerde", "", func(): _mostrar(_jog.fundir(produto, qtd)))
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.disabled = not _jog.pode_fundir(produto, qtd)["ok"]
			botoes.add_child(b)

# ------------------------------------------------------------ conserto (ferreiro)

## Peças que gastam (durabilidade): as gastas e as que estão no conserto.
func pecas_gastas() -> Array:
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	return _jog.itens().filter(func(it):
		var maximo := int(modelos[it["modelo"]]["durabilidade_max"])
		return maximo > 0 and (int(it["durabilidade"]) < maximo or not _jog.item_em_conserto(it["id"]).is_empty()))

## Na bancada: a escolhida; sem escolha, a primeira gasta; sem gasta, a primeira
## equipada que gasta (para mostrar como ela está).
func _peca_da_bancada() -> String:
	if selecionada != "" and not _jog.item(selecionada).is_empty():
		return selecionada
	var gastas := pecas_gastas()
	if not gastas.is_empty():
		return gastas[0]["id"]
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	for esp: String in ["peitoral", "elmo", "escudo", "lanca"]:
		var it := _jog.equipado(esp)
		if not it.is_empty() and int(modelos[it["modelo"]]["durabilidade_max"]) > 0:
			return it["id"]
	return ""

func _montar_consertar() -> void:
	var gastas := pecas_gastas()
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var na_bancada := _peca_da_bancada()
	_lista.add_child(Ui.secao(tr("FERREIRO_PECAS_GASTAS"), "martelo"))
	if gastas.is_empty():
		_lista.add_child(Ui.rotulo(tr("FERREIRO_SEM_GASTAS"), "Suave"))
	for it: Dictionary in gastas:
		var m: Dictionary = modelos[it["modelo"]]
		var id: String = it["id"]
		var b := Ui.botao("", "", "", func(): selecionada = id; montar())
		b.name = id
		b.custom_minimum_size.y = 76
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.button_pressed = id == na_bancada
		_lista.add_child(b)
		var l := Ui.linha(8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		b.add_child(l)
		l.add_child(Ui.quadro(ArteUi.icone_item(it["modelo"]), m["raridade"], 56))
		var v := Ui.coluna(2)
		l.add_child(v)
		var nome := Ui.rotulo(tr("ITEM_" + str(it["modelo"]).to_upper()), "Destaque" if id == na_bancada else "")
		nome.autowrap_mode = TextServer.AUTOWRAP_OFF
		nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		v.add_child(nome)
		var e := _jog.estagio_dano(id)
		v.add_child(Ui.barra(int(it["durabilidade"]), int(m["durabilidade_max"]), _nome_estagio(id),
			"BarraVermelha" if e >= 2 or int(it["durabilidade"]) == 0 else "", 26))
		for no: Control in l.find_children("*", "Control", true, false):
			no.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A fila de conserto (vagas pelo nível do armeiro, como em Equipamentos).
	var fila: Array = _jog.timers().filter(func(t): return t["tipo"] == "conserto")
	_lista.add_child(Ui.secao(tr("FERREIRO_FILA").format({"usadas": fila.size(), "vagas": _jog.vagas_conserto()}), "relogio"))
	if fila.is_empty():
		_lista.add_child(Ui.rotulo(tr("FERREIRO_FILA_VAZIA"), "Suave"))
	for t: Dictionary in fila:
		var linha := Ui.linha(8)
		linha.add_child(Ui.quadro(ArteUi.icone_item(str(_jog.item(t["item"]).get("modelo", ""))), "vazio", 56))
		linha.add_child(Ui.rotulo(tr("ITEM_" + str(_jog.item(t["item"]).get("modelo", "")).to_upper())))
		if ServicoTempo.pronto(int(t["termina_em"])):
			var tid: String = t["id"]
			linha.add_child(Ui.botao(tr("FORJA_PEGAR"), "BotaoVerde", "", func(): _mostrar(_jog.concluir_timer(tid))))
		else:
			linha.add_child(_chip_tempo(ServicoTempo.restante(int(t["termina_em"]))))
		_lista.add_child(linha)

## "Riscada", "Quebrada", "Inteira"...
func _nome_estagio(id: String) -> String:
	var it := _jog.item(id)
	if int(it.get("durabilidade", 1)) == 0:
		return tr("FERREIRO_QUEBRADA")
	var e := _jog.estagio_dano(id)
	return tr("DANO_%d" % e) if e > 0 else tr("FERREIRO_INTEIRA")

## A bancada: a peça como está e como fica depois do conserto, lado a lado.
func _montar_bancada() -> void:
	var id := _peca_da_bancada()
	var vazio := id == ""
	_antes.visible = not vazio
	_depois.visible = not vazio
	$Coluna/Corpo/Cena/Palco/Seta.visible = not vazio
	if vazio:
		_rotulo_antes.text = ""
		_rotulo_depois.text = ""
		_peca.text = tr("FERREIRO_SEM_PECA")
		_consertar.visible = false
		return
	var it := _jog.item(id)
	var m: Dictionary = Balanceamento.ler("itens")["modelos"][it["modelo"]]
	var casa := AparenciaJogador.casa(_jog)
	var e := _jog.estagio_dano(id)
	if _antes.espaco != m["espaco"] or _antes.visual != m["visual"] or _antes.estagio != e:
		_antes.mostrar(m["espaco"], m["visual"], e, casa)
	if _depois.espaco != m["espaco"] or _depois.visual != m["visual"]:
		_depois.mostrar(m["espaco"], m["visual"], 0, casa)
	_antes.modulate = Color(0.75, 0.75, 0.75) if int(it["durabilidade"]) == 0 else Color.WHITE
	var maximo := int(m["durabilidade_max"])
	_rotulo_antes.text = "%s\n%d/%d" % [_nome_estagio(id), int(it["durabilidade"]), maximo]
	_rotulo_depois.text = "%s\n%d/%d" % [tr("FERREIRO_DEPOIS"), maximo, maximo]
	_peca.text = tr("ITEM_" + str(it["modelo"]).to_upper())
	_consertar.visible = true
	var t := _jog.item_em_conserto(id)
	if not t.is_empty():
		var pronto := ServicoTempo.pronto(int(t["termina_em"]))
		_consertar.disabled = not pronto
		_consertar.text = tr("CONSERTO_CONCLUIR") if pronto else tr("FERREIRO_EM_CONSERTO").format(
			{"tempo": Vila.formatar_tempo(ServicoTempo.restante(int(t["termina_em"])))})
		return
	var p := _jog.pode_consertar(id)
	_consertar.disabled = not p["ok"]
	if p.has("ouro"):
		_consertar.text = tr("CONSERTO_CURTO").format({"ouro": p["ouro"], "qtd": p["quantidade"], "material": tr("MATERIAL_" + str(p["material"]).to_upper())}) \
			+ " (%s)" % Vila.formatar_tempo(_jog.duracao_timer(int(p["segundos"])))
	else:
		_consertar.text = tr("ERRO_" + str(p["erro"]).to_upper())

func _ao_consertar() -> void:
	var id := _peca_da_bancada()
	if id == "":
		return
	selecionada = id
	var t := _jog.item_em_conserto(id)
	_mostrar(_jog.concluir_timer(t["id"]) if not t.is_empty() else _jog.consertar(id))

## Tenta melhorar e conta o resultado (deu certo ou falhou sem perder a peça).
func melhorar(id: String) -> void:
	var nome := tr("ITEM_" + str(_jog.item(id)["modelo"]).to_upper())
	var r := _jog.melhorar_peca(id)
	if not r["ok"]:
		_mostrar(r)
		return
	_mensagem.text = tr("FORJA_MELHOROU").format({"item": nome, "nivel": r["nivel"]}) if r["sucesso"] else tr("FORJA_FALHOU").format({"nivel": r["nivel"]})
	_golpe()
	montar()

## O que está na forja ou no forno, com o tempo, e o martelo batendo.
func _montar_oficina() -> void:
	var tipo := "forja" if predio == "armeiro" else "fundicao"
	var ts: Array = _jog.timers().filter(func(t): return t["tipo"] == tipo)
	var vazio := ts.is_empty()
	$Coluna/Oficina.visible = not vazio or tipo == "forja" or aba == "fundir"
	_pegar.visible = false
	_barra.visible = not vazio
	if vazio:
		_agora.visible = false
		_anuncio_b.visible = false
		_status.text = tr("FORJA_LIVRE" if tipo == "forja" else "FORJA_FORNO_LIVRE")
		_parar_martelo()
		return
	var t: Dictionary = ts[0]
	var pronto := ServicoTempo.pronto(int(t["termina_em"]))
	# Ficou pronto agora, com a tela aberta: uma martelada (a primeira conferência só anota).
	if _pronto_visto.has(t["id"]) and pronto and not _pronto_visto[t["id"]]:
		_golpe()
		_som_do_martelo()
	_pronto_visto[t["id"]] = pronto
	var resta := ServicoTempo.restante(int(t["termina_em"]))
	if tipo == "forja":
		var item := tr("ITEM_" + str(t["modelo"]).to_upper())
		_status.text = (tr("FORJA_PRONTA") if pronto else tr("FORJA_NA_FORJA")).format({"item": item})
	else:
		var mat := tr("MATERIAL_" + str(t["produto"]).to_upper())
		_status.text = (tr("FORJA_FUNDIDO_PRONTO") if pronto else tr("FORJA_NO_FORNO")).format({"qtd": int(t["quantidade"]), "material": mat})
	var total := maxi(int(t["termina_em"]) - int(t["inicio_em"]), resta)
	_barra.max_value = maxf(total, 1.0)
	_barra.value = total if pronto else total - resta
	_barra.visible = not pronto
	(_barra.get_node("Texto") as Label).text = Vila.formatar_tempo(resta)
	_pegar.visible = pronto
	_agora.visible = not pronto
	_agora.text = str(_jog.custo_pular(resta))
	_agora_id = t["id"]
	_anuncio_b.visible = not pronto and _jog.pode_recompensa_anuncio("cortar_timer", t["id"])["ok"]
	_anuncio_b.text = TelaBaus.texto_anuncio(_jog, "ANUNCIO_CORTAR")
	if pronto:
		_parar_martelo()
	else:
		_bater_martelo()

func _pegar_pronto() -> void:
	var tipo := "forja" if predio == "armeiro" else "fundicao"
	for t: Dictionary in _jog.timers():
		if t["tipo"] == tipo and ServicoTempo.pronto(int(t["termina_em"])):
			var r := _jog.concluir_timer(t["id"])
			if r["ok"] and r.has("item"):
				var partes: Array[String] = []
				for k: String in r["status"]:
					partes.append(Ui.texto_status(k, int(r["status"][k])))
				_mensagem.text = tr("FORJA_GANHOU").format({"item": tr("ITEM_" + str(r["modelo"]).to_upper()), "status": ", ".join(partes)})
			elif r["ok"]:
				_mensagem.text = "+%d %s" % [r["quantidade"], tr("MATERIAL_" + str(r["produto"]).to_upper())]
			montar()
			return

## Martelo em loop (Tween): sobe e bate, com faíscas a cada golpe. Só desenho,
## sem som.
func _bater_martelo() -> void:
	if _martelo and _martelo.is_valid():
		return
	var m: Control = _bigorna.get_node("Martelo")
	_martelo = create_tween().set_loops()
	_martelo.tween_property(m, "rotation_degrees", 50.0, 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_martelo.tween_property(m, "rotation_degrees", -10.0, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_martelo.tween_callback(_faiscas)

## Toque no ferreiro: o martelo desce e a bigorna soa uma vez.
func _ao_tocar_ferreiro(ev: InputEvent) -> void:
	if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) 			or (ev is InputEventScreenTouch and ev.pressed):
		tocar_no_ferreiro()

func tocar_no_ferreiro() -> void:
	_golpe()
	_som_do_martelo()

## Uma martelada na bigorna, como efeito desta tela (o Audio corta ao sair).
func _som_do_martelo() -> void:
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	if audio and is_visible_in_tree():
		audio.tocar("martelo_bigorna", 0.0, predio)

func _parar_martelo() -> void:
	if _martelo:
		_martelo.kill()
		_martelo = null
	if is_node_ready():
		(_bigorna.get_node("Martelo") as Control).rotation_degrees = 0.0

func _golpe() -> void:
	var m: Control = _bigorna.get_node("Martelo")
	var t := create_tween()
	t.tween_property(m, "rotation_degrees", 50.0, 0.15)
	t.tween_property(m, "rotation_degrees", -10.0, 0.08)
	t.tween_callback(_faiscas)
	t.tween_property(m, "rotation_degrees", 0.0, 0.1)

func _faiscas() -> void:
	var f := FAISCAS.instantiate() as CPUParticles2D
	f.amount = 8
	f.direction = Vector2(0, -1)
	_bigorna.add_child(f)
	f.position = Vector2(46, 12)
	f.emitting = true
	f.finished.connect(f.queue_free)

func _mostrar(r: Dictionary) -> void:
	_mensagem.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	if r["ok"]:
		_golpe()
	montar()
