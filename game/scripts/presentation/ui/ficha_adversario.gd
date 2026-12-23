class_name FichaAdversario
extends PanelContainer
## Ficha do adversário, antes de toda justa do PvE e do PvP: os dois lados
## frente a frente (retrato, nome, alcunha, brasão, poder, habilidade) e, do
## rival, o traço de luta com o ponto fraco. O poder do rival vem colorido
## pela faixa (RegraPve.faixa_poder: verde favorável, amarelo parelha,
## vermelho difícil; números em pve.json > ficha). Botões: Voltar,
## Equipamentos (troca antes de lutar; a ficha se refaz ao voltar) e Lutar.
## Só lê do serviço Jogador; quem abre decide o que Lutar faz.

signal lutar
signal voltar
signal abrir_equipamentos

## Rival mostrado (como rival_para_justa / preparar_pvp / preparar_revanche).
var rival: Dictionary = {}
## Função que refaz o rival depois de trocar o equipamento ({} = mantém).
var _refazer: Callable
var _jog: ServicoJogador
var _cab: CabecalhoTela
var _corpo: HBoxContainer
var _lutar: Button
var _voltar: Button
var _equip: Button

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	theme = load("res://game/scenes/ui/tema_jogo.tres")
	theme_type_variation = "PainelTela"
	var col := Ui.coluna(8)
	col.size_flags_vertical = Control.SIZE_FILL
	add_child(col)
	_cab = CabecalhoTela.new()
	col.add_child(_cab)
	_cab.fechar.connect(_sair)
	_corpo = Ui.linha(12)
	_corpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_corpo)
	var botoes := Ui.linha(12)
	botoes.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_child(botoes)
	_voltar = _botao(botoes, "Voltar", "", "seta_esq")
	_equip = _botao(botoes, "Equipamentos", "", "escudo")
	_lutar = _botao(botoes, "Lutar", "BotaoVerde", "lancas")
	_lutar.custom_minimum_size.x = 260
	_voltar.pressed.connect(_sair)
	_equip.pressed.connect(func(): abrir_equipamentos.emit())
	_lutar.pressed.connect(func(): fechar(); lutar.emit())
	_jog.mudou.connect(func(_s): if visible: atualizar())

func _sair() -> void:
	fechar()
	voltar.emit()

func _botao(pai: Control, nome: String, variacao: String, icone: String) -> Button:
	var b := Ui.botao("", variacao, icone)
	b.name = nome
	b.custom_minimum_size = Vector2(200, 64)
	pai.add_child(b)
	return b

## Abre a ficha do `rv`. `refazer` (opcional) devolve o rival de novo depois
## de trocar o equipamento (o poder do rival não muda; o do jogador, sim).
func abrir(rv: Dictionary, refazer := Callable()) -> void:
	rival = rv
	_refazer = refazer
	visible = true
	atualizar()

func fechar() -> void:
	visible = false

## Refaz tudo (depois de voltar dos Equipamentos, de mudar o idioma...).
func atualizar() -> void:
	if _refazer.is_valid():
		var novo: Dictionary = _refazer.call()
		if not novo.is_empty():
			rival = novo
	_cab.titulo = tr("FICHA_TITULO")
	_voltar.text = tr("FICHA_VOLTAR")
	_equip.text = tr("FICHA_EQUIPAMENTOS")
	_lutar.text = tr("FICHA_LUTAR")
	Ui.limpar(_corpo)
	var pj := _jog.poder_jogador()
	var pr := int(rival.get("poder", 0))
	var id_faixa := faixa()
	var cor := Color(str(_jog.pve()["ficha"]["cores"][id_faixa]))
	_corpo.add_child(_lado_jogador(pj))
	_corpo.add_child(_meio(id_faixa, cor))
	_corpo.add_child(_lado_rival(pr, cor))

## Faixa da ficha para estes poderes (verde, amarelo, vermelho).
func faixa() -> String:
	return RegraPve.faixa_poder(_jog.poder_jogador(), int(rival.get("poder", 0)), _jog.pve()["ficha"])

func _lado_jogador(poder: int) -> PanelContainer:
	var c := Ui.cartao()
	c.name = "Jogador"
	c.size_flags_horizontal = Control.SIZE_FILL
	c.custom_minimum_size.x = 232
	var v := Ui.coluna(4)
	v.size_flags_vertical = Control.SIZE_FILL
	c.add_child(v)
	var ret := RetratoCabeca.new()
	ret.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	var topo := Ui.linha(8)
	topo.alignment = BoxContainer.ALIGNMENT_CENTER
	topo.add_child(_nicho(ret, 128))
	topo.add_child(Ui.imagem(GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(36, 46)), 46))
	v.add_child(topo)
	ret.vestir.call_deferred(_jog)  # as camadas só se montam dentro da árvore
	var nome := str(_jog.cavaleiro().get("nome", ""))
	v.add_child(_centro(Ui.rotulo(nome if nome != "" else tr("FICHA_VOCE"), "Destaque")))
	v.add_child(_centro(Ui.rotulo(str(_jog.casa().get("nome", "")), "Suave")))
	v.add_child(_centro(_poder(poder, Ui.OURO)))
	var nomes: Array[String] = []
	for h: String in _jog.habilidades_em_uso():
		nomes.append(tr("HABILIDADE_" + h.to_upper()))
	v.add_child(_centro(Ui.rotulo(tr("FICHA_SUAS_HABILIDADES").format({"lista": ", ".join(nomes) if not nomes.is_empty() else "—"}))))
	# As condições da revanche ficam deste lado, onde sobra espaço.
	if rival.get("revanche", false):
		v.add_child(_centro(Ui.rotulo(tr("FICHA_REVANCHE").format({"bonus": int(rival.get("bonus_revanche", 0)),
			"pct": int(_jog.pve()["revanche"]["recompensa_pct"])}), "Destaque")))
	return c

func _meio(faixa_id: String, cor: Color) -> VBoxContainer:
	var v := Ui.coluna(6, false)
	v.custom_minimum_size.x = 116
	var i := Ui.icone("lancas", 78)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(i)
	v.add_child(_centro(Ui.rotulo(tr("DUELO_CONTRA"), "Suave", false)))
	var f := _centro(Ui.rotulo(tr("FICHA_FAIXA_" + faixa_id.to_upper()), "Titulo", false)) as Label
	f.name = "Faixa"
	f.add_theme_color_override("font_color", cor)
	v.add_child(f)
	return v

func _lado_rival(poder: int, cor: Color) -> PanelContainer:
	var c := Ui.cartao("Destaque" if rival.get("campeao", false) else "")
	c.name = "Rival"
	var v := Ui.coluna(5)
	v.size_flags_vertical = Control.SIZE_FILL
	c.add_child(v)
	var topo := Ui.linha(12)
	v.add_child(topo)
	var ret := RetratoRival.new()
	ret.name = "Retrato"
	ret.custom_minimum_size = Vector2(128, 128)
	var nome := tr(str(rival.get("nome_chave", "")))
	ret.mostrar(rival, "neutro", true)
	topo.add_child(ret)
	var id := Ui.coluna(4)
	topo.add_child(id)
	id.add_child(Ui.rotulo(nome, "Destaque"))
	if str(rival.get("alcunha", "")) != "":
		id.add_child(Ui.rotulo(tr(rival["alcunha"]), "Suave"))
	id.add_child(_poder(poder, cor))
	v.add_child(_com_icone("raio", Ui.rotulo(_texto_habilidade())))
	var traco := str(rival.get("traco", ""))
	if traco != "":
		var t := Ui.rotulo(tr("FICHA_TRACO").format({"nome": tr("TRACO_" + traco.to_upper())}) + " — " + tr("TRACO_%s_DESC" % traco.to_upper()))
		t.name = "Traco"
		v.add_child(_com_icone("coroa", t))
		v.add_child(_com_icone("alvo", Ui.rotulo(tr("FICHA_FRAQUEZA").format({"texto": tr("TRACO_%s_FRAQUEZA" % traco.to_upper())}), "Certo")))
	elif not rival.get("pvp", false):
		v.add_child(_com_icone("coroa", Ui.rotulo(tr("FICHA_SEM_TRACO"), "Suave")))
	if rival.get("nemesis", false):
		v.add_child(Ui.rotulo(tr("FICHA_ENCONTROS").format({"n": int(rival.get("encontros", 0)), "bonus": int(rival.get("bonus_encontro", 0))}), "Suave"))
	return c

func _poder(n: int, cor: Color) -> PanelContainer:
	var c := Ui.chip("lancas", "")
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var l := Ui.rotulo(tr("FICHA_PODER").format({"n": n}), "", false)
	l.name = "Poder"
	l.add_theme_color_override("font_color", cor)
	c.get_child(0).add_child(l)
	return c

func _nicho(dentro: Control, lado: int) -> Panel:
	var p := Panel.new()
	p.theme_type_variation = "Nicho"
	p.custom_minimum_size = Vector2(lado, lado)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(dentro)
	return p

func _com_icone(nome: String, l: Label) -> HBoxContainer:
	var h := Ui.linha(8)
	var i := Ui.icone(nome)
	i.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(i)
	h.add_child(l)
	return h

func _centro(c: Control) -> Control:
	if c is Label:
		(c as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	else:
		c.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return c

## "Habilidade: X (anulada por Y)" pela família da habilidade do rival.
func _texto_habilidade() -> String:
	var lado: Dictionary = rival.get("lado", {})
	var lista: Array = lado.get("habilidades", []) if lado.get("habilidades") is Array else []
	if lista.is_empty() and str(lado.get("habilidade", "")) != "":
		lista = [lado["habilidade"]]
	if lista.is_empty():
		return tr("FICHA_SEM_HABILIDADE")
	var defs: Dictionary = Balanceamento.ler("impacto")["habilidades"]
	var partes: Array[String] = []
	for h: String in lista:
		var txt := tr("HABILIDADE_" + h.to_upper())
		var contra := que_anula(h, defs)
		if contra != "":
			txt += " " + tr("FICHA_ANULADA_POR").format({"nome": tr("HABILIDADE_" + contra.to_upper())})
		partes.append(txt)
	return tr("FICHA_HABILIDADE").format({"nome": ", ".join(partes)})

## Habilidade de base que anula a família de `h` ("" se nenhuma).
static func que_anula(h: String, defs: Dictionary) -> String:
	var fam := str(defs.get(h, {}).get("familia", ""))
	for b in ["investida", "golpe_pesado", "bloqueio"]:
		if fam != "" and str(defs.get(b, {}).get("vence", "")) == fam:
			return b
	return ""

func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and visible and _cab != null:
		atualizar()
