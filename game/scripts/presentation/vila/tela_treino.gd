class_name TelaTreino
extends PanelContainer
## Telas do campo de treino e do estábulo (Pacote 2.7), abertas pela vila.
##   Campo de treino: a cena do cavaleiro treinando contra o alvo do atributo
##     escolhido e os cartões dos atributos (CenaCampoTreino); treinar (vagas,
##     custo e tempo pela curva dos dados) e concluir pelo botão da cena.
##   Estábulo: a cena da baia com o cavalo ativo vestido e a troca das peças
##     do cavalo (CenaEstabulo), e ao lado os cavalos (pelagem, atributos,
##     fôlego, estado), usar na justa e treinar (cavalo em treino não corre;
##     o ativo não treina). A tela fica mais larga para caber a cena.
## Tudo pelo serviço Jogador; a tela só mostra e pede.

signal abrir_habilidades

var predio := ""
var _jog: ServicoJogador
var _habilidades: Button
var _acumulado := 0.0

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _lista: VBoxContainer = $Coluna/Corpo/Rolagem/Lista
@onready var _cena: CenaEstabulo = $Coluna/Corpo/Cena
@onready var _campo: CenaCampoTreino = $Coluna/Corpo/CenaCampo
@onready var _melhorar: Button = $Coluna/Botoes/Melhorar
@onready var _erro: Label = $Coluna/Erro

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_erro.visible = false
	_cab.fechar.connect(fechar)
	_melhorar.pressed.connect(func(): _mostrar(_jog.melhorar_predio(predio)))
	# Campo de treino: abre as habilidades especiais (3.16).
	_habilidades = Ui.botao(tr("HABS_ABRIR"), "BotaoOuro", "raio", func(): abrir_habilidades.emit())
	_habilidades.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	$Coluna/Botoes.add_child(_habilidades)
	$Coluna/Botoes.move_child(_habilidades, 0)
	_cena.configurar(_jog)
	_cena.resultado.connect(_mostrar)
	_campo.configurar(_jog, _lista)
	_campo.resultado.connect(_mostrar)
	_jog.mudou.connect(func(_s): if visible: montar())

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and _habilidades != null:
		_habilidades.text = tr("HABS_ABRIR")
		if visible:
			montar()

func abrir(nome: String) -> void:
	predio = nome
	_erro.text = ""
	_erro.visible = false
	_habilidades.visible = nome == "campo_treino"
	_cena.visible = nome == "estabulo"
	_campo.visible = nome == "campo_treino"
	visible = true
	if nome == "estabulo":
		_cena.reiniciar()
	else:
		Ui.limpar(_lista)
		_campo.reiniciar()
	montar()

func fechar() -> void:
	visible = false
	predio = ""

func _process(delta: float) -> void:
	_acumulado += delta
	if visible and _acumulado >= 1.0:
		_acumulado = 0.0
		montar()

func montar() -> void:
	_cab.titulo = tr("PREDIO_" + predio.to_upper())
	Ui.limpar(_cab.esquerda)
	_cab.esquerda.add_child(Ui.chip("martelo", tr("FORJA_NIVEL_PREDIO").format({"n": _jog.predio_nivel(predio)})))
	_cab.esquerda.add_child(Ui.chip("relogio", tr("TREINO_VAGAS").format({"usadas": _jog.treinos_em(predio).size(), "vagas": _jog.vagas_treino(predio)})))
	var p := _jog.pode_melhorar(predio)
	_melhorar.disabled = not p["ok"]
	_melhorar.text = tr("VILA_MELHORAR").format({"ouro": p.get("ouro", 0), "tempo": Vila.formatar_tempo(_jog.duracao_timer(int(p.get("segundos", 0))))}) \
		if p.has("ouro") else tr("ERRO_" + str(p["erro"]).to_upper())
	if predio == "campo_treino":
		_campo.atualizar()  # cartões na lista, refeitos só quando mudam
	else:
		Ui.limpar(_lista)
		_cena.atualizar()
		_montar_estabulo()

## Cavalos do estábulo (GDD A vila > Interface legível no celular): um cartão
## por cavalo com o estado, o fôlego e os atributos em barras com o valor; o
## cavalo que não está em uso ganha um botão de treinar por atributo.
func _montar_estabulo() -> void:
	var cfg := Balanceamento.ler("treino")
	var ativo: String = _jog.estado["cavalo_ativo"]
	var por_cavalo := {}
	for t: Dictionary in _jog.treinos_em("estabulo"):
		por_cavalo[t["cavalo"]] = t
	var teto := int(cfg["teto_atributo"])
	for c: Dictionary in _jog.cavalos():
		var id: String = c["id"]
		var em_uso := id == ativo
		var treinavel := not em_uso and not por_cavalo.has(id)
		var cartao := Ui.cartao("Destaque" if em_uso else "")
		_lista.add_child(cartao)
		var caixa := Ui.coluna(5)
		cartao.add_child(caixa)
		var cab := Ui.linha(8)
		caixa.add_child(cab)
		var textos := Ui.coluna(0)
		cab.add_child(textos)
		textos.add_child(Ui.rotulo(tr("PELAGEM_" + str(c["pelagem"]).to_upper()), "Destaque"))
		var estado_txt := "CAVALO_ATIVO" if em_uso else ("CAVALO_TREINANDO" if por_cavalo.has(id) else "CAVALO_DESCANSANDO")
		var cansado := _jog.cavalo_cansado(id)
		if cansado:
			estado_txt += "_CANSADO"
		textos.add_child(Ui.rotulo(tr(estado_txt), "Erro" if cansado else "Suave"))
		if treinavel:
			cab.add_child(Ui.botao(tr("CAVALO_USAR"), "BotaoVerde", "", func(): _mostrar(_jog.usar_cavalo(id))))
		var maximo := int(cfg["folego_cavalo"]["maximo"])
		caixa.add_child(Ui.barra(_jog.folego_cavalo(id), maximo, "%s %d/%d" % [tr("CAVALO_FOLEGO_AGORA"), _jog.folego_cavalo(id), maximo], "BarraAzul", 26))
		if treinavel:
			var custo := Ui.linha(6)
			custo.add_child(Ui.rotulo(tr("TREINO_CADA").format({"ganho": int(cfg["ganho_pontos"])}), "Suave", false))
			custo.add_child(Ui.chip("ouro", str(_jog.custo_treino()), "Erro" if _jog.ouro() < _jog.custo_treino() else ""))
			custo.add_child(Ui.chip("relogio", Vila.formatar_tempo(_jog.duracao_timer(_jog.duracao_treino()))))
			caixa.add_child(custo)
		for a: String in cfg["atributos_cavalo"]:
			var linha := Ui.linha(8)
			caixa.add_child(linha)
			linha.add_child(Ui.icone(Ui.ICONES[a]))
			var col := Ui.coluna(1)
			linha.add_child(col)
			col.add_child(Ui.rotulo(tr("ATRIBUTO_" + a.to_upper())))
			var b := Ui.barra(int(c["atributos"][a]), teto, str(int(c["atributos"][a])), "", 26)
			(b.get_node("Texto") as Label).name = "Valor_" + a
			col.add_child(b)
			if treinavel:
				var mais := Ui.botao("+%d" % int(cfg["ganho_pontos"]), "BotaoVerde", "", func(): _mostrar(_jog.treinar_cavalo(id, a)))
				mais.disabled = int(c["atributos"][a]) >= teto or _jog.ouro() < _jog.custo_treino()
				linha.add_child(mais)
		if por_cavalo.has(id):
			caixa.add_child(_botao_timer(por_cavalo[id]))

## Treino em andamento: a barra com o tempo; pronto, o botão de concluir.
func _botao_timer(t: Dictionary) -> Control:
	if ServicoTempo.pronto(int(t["termina_em"])):
		var b := Ui.botao(tr("TREINO_CONCLUIR"), "BotaoVerde", "certo", func(): _mostrar(_jog.concluir_timer(t["id"])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return b
	var resta := ServicoTempo.restante(int(t["termina_em"]))
	var total := maxi(int(t["termina_em"]) - int(t["inicio_em"]), resta)
	return Ui.barra(total - resta, total, tr("TREINO_EM_ANDAMENTO").format({"tempo": Vila.formatar_tempo(resta)}), "BarraVerde", 30)

func _mostrar(r: Dictionary) -> void:
	_erro.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	_erro.visible = _erro.text != ""
