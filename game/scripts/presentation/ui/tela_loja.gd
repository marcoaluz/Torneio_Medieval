class_name TelaLoja
extends PanelContainer
## Loja (Pacote 3.18, GDD Monetização): abas Ofertas, Gemas, VIP, Passe
## (trilha grátis e premium lado a lado), Cosméticos e Materiais (limite por
## dia). Produtos em vitrine (cartões lado a lado); compras com dinheiro usam
## o provedor de TESTE até a 3.7 (a tela avisa); compras com gemas valem de
## verdade. Tudo pelo serviço Jogador.

var aba := "ofertas"
var _jog: ServicoJogador

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _info: Label = $Coluna/Info
@onready var _abas: HBoxContainer = $Coluna/Abas
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _mensagem: Label = $Coluna/Mensagem

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(func(): visible = false)
	_cab.recursos(["ouro", "gemas"])
	_jog.mudou.connect(func(_s): if visible: montar())

func abrir(qual := "") -> void:
	aba = qual if qual != "" else ("ofertas" if not _jog.ofertas().is_empty() else "gemas")
	_mensagem.text = ""
	visible = true
	montar()

func montar() -> void:
	_cab.titulo = tr("LOJA_TITULO")
	var avisos: Array[String] = []
	if _jog.vip_ativo():
		avisos.append(tr("LOJA_VIP_ATE").format({"tempo": Vila.formatar_tempo(int(_jog.estado["loja"]["vip_ate"]) - ServicoTempo.agora())}))
	if _jog.loja_de_teste():
		avisos.append(tr("LOJA_TESTE"))
	_info.text = "  ".join(avisos)
	_info.visible = not avisos.is_empty()
	_mensagem.visible = _mensagem.text != ""
	var lista := []
	for a: String in ["ofertas", "gemas", "vip", "passe", "cosmeticos", "materiais"]:
		lista.append([a, tr("LOJA_ABA_" + a.to_upper()), a == "ofertas" and not _jog.ofertas().is_empty()])
	Ui.abas(_abas, lista, aba, func(a): aba = a; montar())
	Ui.limpar(_lista)
	match aba:
		"ofertas": _montar_ofertas()
		"gemas": _montar_gemas()
		"vip": _montar_vip()
		"passe": _montar_passe()
		"cosmeticos": _montar_cosmeticos()
		"materiais": _montar_materiais()

func _montar_ofertas() -> void:
	var os := _jog.ofertas()
	if os.is_empty():
		_lista.add_child(Ui.vazio(tr("LOJA_SEM_OFERTAS"), "bolsa"))
	for o: Dictionary in os:
		var c := Ui.cartao("Destaque")
		_lista.add_child(c)
		var l := Ui.linha(14)
		c.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_bolsa"), "lendario", 84))
		var meio := Ui.coluna(6)
		l.add_child(meio)
		meio.add_child(Ui.rotulo(tr("OFERTA_" + str(o["id"]).to_upper()), "Destaque"))
		meio.add_child(Ui.recompensa(o["conteudo"]))
		var tempo := Ui.linha(5)
		tempo.add_child(Ui.icone("relogio"))
		tempo.add_child(Ui.rotulo(tr("LOJA_ACABA_EM").format({"tempo": Vila.formatar_tempo(int(o["ate"]) - ServicoTempo.agora())}), "Suave"))
		meio.add_child(tempo)
		l.add_child(_preco(str(o["preco"]), "BotaoVerde", "", func(): _resposta(_jog.comprar(o["id"]))))

## Vitrine: cartões lado a lado com figura, nome e botão de preço.
func _vitrine(colunas: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = colunas
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_child(g)
	return g

func _produto(grade: GridContainer, tex: Texture2D, nome: String, detalhe: String, botao: Button, estado := "", lado := 72) -> void:
	var c := Ui.cartao(estado)
	grade.add_child(c)
	var v := Ui.coluna(6)
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(v)
	var figura := Ui.imagem(tex, lado)
	figura.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(figura)
	var n := Ui.rotulo(nome)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(n)
	if detalhe != "":
		var d := Ui.rotulo(detalhe, "Suave")
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(d)
	botao.size_flags_horizontal = Control.SIZE_FILL
	v.add_child(botao)

func _preco(texto: String, variacao: String, nome_icone: String, acao: Callable) -> Button:
	var b := Ui.botao(texto, variacao, nome_icone, acao)
	b.custom_minimum_size.x = 130
	return b

func _montar_gemas() -> void:
	var pacotes: Array = _jog.cfg_loja()["gemas"]
	var g := _vitrine(mini(pacotes.size(), 4))
	for i in pacotes.size():
		var p: Dictionary = pacotes[i]
		_produto(g, ArteUi.textura("icone_gema"), "%d" % int(p["gemas"]), "", _preco(str(p["preco"]), "BotaoVerde", "",
			func(): _resposta(_jog.comprar(p["id"]))), "Destaque" if i == pacotes.size() - 1 else "", mini(52 + i * 16, 104))

func _montar_vip() -> void:
	var v: Dictionary = Balanceamento.ler("economia")["vip"]
	var cfg := _jog.cfg_loja()
	var c := Ui.cartao("Destaque")
	_lista.add_child(c)
	var l := Ui.linha(14)
	c.add_child(l)
	l.add_child(Ui.quadro(ArteUi.textura("icone_coroa"), "lendario", 84))
	var meio := Ui.coluna(6)
	l.add_child(meio)
	meio.add_child(Ui.rotulo(tr("LOJA_VIP"), "Destaque"))
	for par in [["relogio", tr("LOJA_VIP_TIMER").format({"n": int(v["timer_reducao_pct"])})], ["forca", tr("LOJA_VIP_VAGA")],
			["folego", tr("LOJA_VIP_FOLEGO").format({"n": int(v["folego_recuperacao_extra_pct"])})], ["certo", tr("LOJA_VIP_ANUNCIOS")],
			["gema", tr("LOJA_VIP_GEMAS").format({"n": int(v["gemas_mes"])})]]:
		var li := Ui.linha(8)
		li.add_child(Ui.icone(par[0]))
		li.add_child(Ui.rotulo(par[1]))
		meio.add_child(li)
	l.add_child(_preco(str(cfg["vip"]["preco"]), "BotaoVerde", "", func(): _resposta(_jog.comprar(cfg["vip"]["id"]))))

func _montar_cosmeticos() -> void:
	var lj: Dictionary = _jog.estado["loja"]
	for c: Dictionary in _jog.cfg_loja()["cosmeticos"]:
		var tem: bool = (lj["cosmeticos"] as Array).has(c["id"])
		var em_uso: bool = lj["frase"] == c["id"] or lj["vitoria"] == c["id"]
		var cart := Ui.cartao("Destaque" if em_uso else "")
		_lista.add_child(cart)
		var l := Ui.linha()
		cart.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_missoes" if str(c["id"]).begins_with("frase") else "icone_estrela"), "epico"))
		l.add_child(Ui.rotulo(tr("COSMETICO_" + str(c["id"]).to_upper())))
		if tem:
			l.add_child(_preco(tr("LOJA_EM_USO") if em_uso else tr("LOJA_USAR"), "", "certo" if em_uso else "", func(): _resposta(_jog.usar_cosmetico("" if em_uso else c["id"]))))
		else:
			l.add_child(_preco(str(int(c["gemas"])), "BotaoOuro", "gema", func(): _resposta(_jog.comprar_com_gemas(c["id"]))))

func _montar_materiais() -> void:
	var g := _vitrine(4)
	for m: Dictionary in _jog.cfg_loja()["materiais"]:
		var resta := _jog.compras_restantes_hoje(m["material"])
		var b := _preco(str(int(m["gemas"])), "BotaoOuro", "gema", func(): _resposta(_jog.comprar_com_gemas(m["material"])))
		b.disabled = resta <= 0
		_produto(g, ArteUi.textura("icone_" + str(Ui.ICONES.get(m["material"], "sucata"))), "%d× %s" % [int(m["quantidade"]), tr("MATERIAL_" + str(m["material"]).to_upper())],
			tr("LOJA_RESTAM_HOJE").format({"n": resta}), b, "" if resta > 0 else "Apagado", 52)

func _montar_passe() -> void:
	var p := _jog.passe()
	var topo := Ui.cartao("Destaque")
	_lista.add_child(topo)
	var lt := Ui.linha()
	topo.add_child(lt)
	var info := Ui.coluna(6)
	lt.add_child(info)
	info.add_child(Ui.rotulo(tr("LOJA_PASSE_NIVEL").format({"temporada": p["temporada"], "nivel": p["nivel"], "niveis": p["niveis"]}), "Destaque"))
	var xp := int(p["xp"]) % int(p["xp_nivel"])
	info.add_child(Ui.barra(xp, int(p["xp_nivel"]), "%d/%d XP" % [xp, int(p["xp_nivel"])], "BarraAzul"))
	if not p["premium"]:
		var pp: Dictionary = _jog.cfg_loja()["passe"]
		lt.add_child(_preco(tr("LOJA_PASSE_COMPRAR").format({"preco": pp["preco"]}), "BotaoVerde", "coroa", func(): _resposta(_jog.comprar(pp["id"]))))
	for n in range(1, int(p["niveis"]) + 1):
		var rec := _jog.recompensa_passe(n)
		var aberto := n <= int(p["nivel"])
		var linha := Ui.linha(8)
		var num := Ui.chip("", str(n), "Destaque" if aberto else "Suave")
		num.custom_minimum_size.x = 48
		(num.find_child("Texto", true, false) as Label).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		(num.find_child("Texto", true, false) as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		linha.add_child(num)
		for trilha: String in ["gratis", "premium"]:
			var feito: bool = (p["gratis"] if trilha == "gratis" else p["premium_resgatados"]).has(n)
			var pode: bool = not feito and aberto and (trilha == "gratis" or p["premium"])
			var c := Ui.cartao("Apagado" if feito or (trilha == "premium" and not p["premium"]) else ("Pronto" if pode else ""))
			linha.add_child(c)
			var l := Ui.linha(6)
			c.add_child(l)
			if trilha == "premium":
				l.add_child(Ui.icone("coroa" if p["premium"] else "cadeado"))
			l.add_child(Ui.recompensa(rec[trilha]))
			if feito:
				l.add_child(Ui.icone("certo"))
			elif pode:
				var nn := n
				l.add_child(Ui.botao(tr("METAS_RESGATAR"), "BotaoVerde", "", func(): _resposta(_jog.resgatar_passe(nn, trilha))))
			c.custom_minimum_size.y = 50
			for filho in l.get_children():
				(filho as Control).size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_lista.add_child(linha)

## Conteúdo em texto ("+100 gemas, Baú de ferro, 10 lingotes...").
func texto_conteudo(c: Dictionary) -> String:
	var partes: Array[String] = []
	for k: String in c:
		match k:
			"gemas": partes.append(tr("LOJA_GEMAS").format({"n": int(c[k])}))
			"ouro": partes.append("+%d %s" % [int(c[k]), tr("MATERIAL_OURO_MOEDAS")])
			"bau": partes.append(tr("BAU_" + str(c[k]).to_upper()))
			"projeto": partes.append(tr("LOJA_PROJETO"))
			_: partes.append("+%d %s" % [int(c[k]), tr("MATERIAL_" + k.to_upper())])
	return ", ".join(partes)

func _resposta(r: Dictionary) -> void:
	_mensagem.text = tr("LOJA_FEITO") if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	montar()
