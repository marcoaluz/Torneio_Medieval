class_name TelaMissoes
extends PanelContainer
## Missões e glória (Pacote 3.21): abas Diárias, Semanais, Login (7 primeiros
## dias), Conquistas (com os títulos para escolher; o arauto anuncia o título
## antes da justa). No topo, o renome e a faixa (que mexe com a torcida e
## abre convites). Cada missão é um cartão com a barra do progresso e as
## etiquetas do prêmio; o verde é o que já dá para pegar. Tudo pelo serviço
## Jogador.

## Evento contado (metas.json) -> ícone do cartão.
const ICONES_EVENTO := {"justa": "lancas", "vitoria": "taca", "tres_estrelas": "estrela", "derrubada": "alvo",
	"torneio_vencido": "coroa", "regiao_vencida": "coroa", "sequencia": "raio", "bau_aberto": "bau", "peca_nova": "projeto",
	"treino": "forca", "forja": "martelo", "melhoria_peca": "martelo", "melhoria_10": "martelo", "predio": "martelo"}

var aba := "diarias"
var _jog: ServicoJogador

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _renome: HBoxContainer = $Coluna/Renome
@onready var _abas: HBoxContainer = $Coluna/Abas
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _mensagem: Label = $Coluna/Mensagem

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(func(): visible = false)
	_jog.mudou.connect(func(_s): if visible: montar())

func abrir(qual := "diarias") -> void:
	aba = qual
	_mensagem.text = ""
	_mensagem.visible = _mensagem.text != ""
	visible = true
	montar()

func montar() -> void:
	_cab.titulo = tr("METAS_TITULO")
	_montar_renome()
	var m := _jog.missoes()
	var pronta := func(tipo): return m[tipo].any(func(x): return x["pronta"])
	Ui.abas(_abas, [["diarias", tr("METAS_ABA_DIARIAS"), pronta.call("diarias")], ["semanais", tr("METAS_ABA_SEMANAIS"), pronta.call("semanais")],
		["login", tr("METAS_ABA_LOGIN"), _jog.login_hoje()["pode"]], ["conquistas", tr("METAS_ABA_CONQUISTAS")]], aba,
		func(a): aba = a; montar())
	Ui.limpar(_lista)
	match aba:
		"diarias", "semanais": _montar_missoes(aba)
		"login": _montar_login()
		"conquistas": _montar_conquistas()

func _montar_renome() -> void:
	Ui.limpar(_renome)
	var f := _jog.faixa_renome()
	_renome.add_child(Ui.icone("renome", 32))
	_renome.add_child(Ui.rotulo(tr("METAS_RENOME").format({"renome": _jog.renome(), "faixa": tr("FAIXA_" + str(f["nome"]).to_upper())}), "Destaque", false))
	var prox := int(f["proxima"])
	if prox >= 0:
		_renome.add_child(Ui.barra(_jog.renome(), prox, tr("METAS_PROXIMA_FAIXA").format({"falta": prox - _jog.renome()})))
	_renome.visible = true

func _montar_missoes(tipo: String) -> void:
	for m: Dictionary in _jog.missoes()[tipo]:
		var c := Ui.cartao("Apagado" if m["resgatada"] else ("Pronto" if m["pronta"] else ""))
		_lista.add_child(c)
		var l := Ui.linha()
		c.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_" + ICONES_EVENTO.get(_evento_da_missao(tipo, m["id"]), "missoes")), "lendario" if m["pronta"] else "vazio"))
		var meio := Ui.coluna()
		l.add_child(meio)
		meio.add_child(Ui.rotulo(tr("MISSAO_" + str(m["id"]).to_upper())))
		meio.add_child(Ui.barra(int(m["progresso"]), int(m["meta"]), "%d/%d" % [mini(int(m["progresso"]), int(m["meta"])), int(m["meta"])],
			"BarraVerde" if int(m["progresso"]) >= int(m["meta"]) else ""))
		var premio := Ui.recompensa(m["recompensa"])
		premio.size_flags_horizontal = Control.SIZE_FILL
		premio.custom_minimum_size.x = 170
		premio.alignment = FlowContainer.ALIGNMENT_CENTER
		premio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(premio)
		var id: String = m["id"]
		var b := Ui.botao(tr("METAS_RESGATADA") if m["resgatada"] else tr("METAS_RESGATAR"), "BotaoVerde", "certo" if m["resgatada"] else "",
			func(): _resposta(_jog.resgatar_missao(id)))
		b.custom_minimum_size.x = 130
		b.disabled = not m["pronta"]
		l.add_child(b)

func _evento_da_missao(tipo: String, id: String) -> String:
	for d: Dictionary in _jog.cfg_metas()["missoes"][tipo]:
		if d["id"] == id:
			return d["evento"]
	return ""

## Os sete primeiros dias lado a lado, como um calendário.
func _montar_login() -> void:
	var h := _jog.login_hoje()
	var tabela: Array = _jog.cfg_metas()["login"]
	var feitos := int(_jog.estado["metas"]["login"]["dias"])
	var grade := GridContainer.new()
	grade.columns = 4
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_child(grade)
	for i in tabela.size():
		var hoje: bool = i == feitos and h["pode"]
		var c := Ui.cartao("Apagado" if i < feitos else ("Pronto" if hoje else ""))
		c.custom_minimum_size.y = 146
		grade.add_child(c)
		var v := Ui.coluna(6)
		c.add_child(v)
		var t := Ui.rotulo(tr("METAS_LOGIN_DIA").format({"n": i + 1}), "Destaque" if hoje else "Suave", false)
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(t)
		var premio := Ui.recompensa(tabela[i])
		premio.alignment = FlowContainer.ALIGNMENT_CENTER
		v.add_child(premio)
		if i < feitos:
			var ok := Ui.icone("certo", 40)
			ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			v.add_child(ok)
		elif hoje:
			v.add_child(Ui.botao(tr("METAS_RESGATAR"), "BotaoVerde", "", func(): _resposta(_jog.resgatar_login())))

func _montar_conquistas() -> void:
	for c: Dictionary in _jog.conquistas():
		var cart := Ui.cartao("Destaque" if c["feita"] else "")
		_lista.add_child(cart)
		var l := Ui.linha()
		cart.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_" + ICONES_EVENTO.get(c.get("evento", ""), "taca")), "lendario" if c["feita"] else "vazio"))
		var meio := Ui.coluna()
		l.add_child(meio)
		meio.add_child(Ui.rotulo(tr("CONQUISTA_" + str(c["id"]).to_upper())))
		if c["feita"]:
			if c.has("titulo"):
				meio.add_child(Ui.rotulo(tr("METAS_TITULO_DA").format({"titulo": tr("TITULO_" + str(c["titulo"]).to_upper())}), "Destaque"))
		else:
			meio.add_child(Ui.barra(int(c["progresso"]), int(c["meta"]), "%d/%d" % [int(c["progresso"]), int(c["meta"])]))
			if c.has("titulo"):
				meio.add_child(Ui.rotulo(tr("METAS_TITULO_DA").format({"titulo": tr("TITULO_" + str(c["titulo"]).to_upper())}), "Suave"))
		var premio := Ui.recompensa(c.get("recompensa", {}))
		premio.size_flags_horizontal = Control.SIZE_FILL
		premio.custom_minimum_size.x = 170
		premio.alignment = FlowContainer.ALIGNMENT_CENTER
		premio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(premio)
		if c["feita"]:
			l.add_child(Ui.icone("certo", 40))
	_lista.add_child(Ui.secao(tr("METAS_TITULOS"), "coroa"))
	for ti: String in [""] + _jog.titulos():
		var usando := _jog.titulo() == ti
		var cart := Ui.cartao("Destaque" if usando else "")
		_lista.add_child(cart)
		var l := Ui.linha()
		cart.add_child(l)
		l.add_child(Ui.rotulo(tr("METAS_SEM_TITULO") if ti == "" else tr("TITULO_" + ti.to_upper()), "Destaque" if usando else ""))
		var b := Ui.botao(tr("METAS_USANDO") if usando else tr("METAS_USAR"), "", "", func(): _resposta(_jog.definir_titulo(ti)))
		b.custom_minimum_size.x = 130
		b.disabled = usando
		l.add_child(b)

## Recompensa em texto: "+30 ouro, +1 chave, baú de ferro" (mensagem de baixo).
func texto_recompensa(r: Dictionary) -> String:
	var partes: Array[String] = []
	if r.has("ouro"):
		partes.append("+%d %s" % [int(r["ouro"]), tr("MATERIAL_OURO_MOEDAS")])
	if r.has("xp"):
		partes.append("+%d XP" % int(r["xp"]))
	if r.has("fragmentos"):
		partes.append("+%d %s" % [int(r["fragmentos"]), tr("MATERIAL_FRAGMENTOS")])
	if r.has("chaves"):
		partes.append(tr("METAS_CHAVES").format({"n": int(r["chaves"])}))
	if r.has("bau"):
		partes.append(tr("BAU_" + str(r["bau"]).to_upper()))
	return ", ".join(partes)

func _resposta(r: Dictionary) -> void:
	if not r["ok"]:
		_mensagem.text = tr("ERRO_" + str(r["erro"]).to_upper())
		_mensagem.visible = _mensagem.text != ""
	else:
		_mensagem.text = texto_recompensa(r.get("recompensa", {}))
		_mensagem.visible = _mensagem.text != ""
	montar()
