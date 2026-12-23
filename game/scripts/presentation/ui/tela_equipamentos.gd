class_name TelaEquipamentos
extends PanelContainer
## Tela de Equipamentos, dentro do armeiro (Pacote 2.8, GDD Equipamentos):
## abas Cavaleiro e Cavalo, retrato grande no centro, espaços de peça em
## volta (game/data/personagem/espacos.json; só aparece espaço que tem peça no
## jogo). Tocar num espaço mostra as peças do inventário dele em quadros com a
## cor da raridade; tocar numa peça já mostra no personagem (pré-visualização)
## e compara os status com a peça em uso antes de equipar. Guarda-roupa: usar
## só a aparência de uma peça sobre os status de outra. Peças de troféu dos
## campeões (penacho, manta, estandarte; só aparência) aparecem nos espaços
## delas e vão por cima do que estiver no espaço. Tudo pelo serviço Jogador.

signal fechada

const ESPACOS := "res://game/data/personagem/espacos.json"
const LADO_ESPACO := 72
const LADO_PECA := 76

var aba := "cavaleiro"
var espaco := ""          ## espaço com a lista aberta
var selecionado := ""     ## id da peça mostrada nos detalhes
var trofeu_sel := ""      ## peça de troféu mostrada (itens.json > pecas_trofeu)
var _jog: ServicoJogador
var _espacos: Dictionary
var _botoes_espaco := {}
var _avisar := ""

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _abas: HBoxContainer = $Coluna/Corpo/Figura/Abas
@onready var _esquerda: VBoxContainer = $Coluna/Corpo/Figura/Meio/Esquerda
@onready var _direita: VBoxContainer = $Coluna/Corpo/Figura/Meio/Direita
@onready var _bandeira: TextureRect = $Coluna/Corpo/Figura/Meio/Centro/Bandeira
@onready var _retrato: CamadasPersonagem = $Coluna/Corpo/Figura/Meio/Centro/Retrato
@onready var _retrato_cavalo: CamadasPersonagem = $Coluna/Corpo/Figura/Meio/Centro/RetratoCavalo
@onready var _titulo_pecas: Label = $Coluna/Corpo/Pecas/Coluna/Titulo
@onready var _rolagem: ScrollContainer = $Coluna/Corpo/Pecas/Coluna/Rolagem
@onready var _lista: HFlowContainer = $Coluna/Corpo/Pecas/Coluna/Rolagem/Lista
@onready var _detalhes: VBoxContainer = $Coluna/Corpo/Pecas/Coluna/Detalhes
@onready var _botoes: GridContainer = $Coluna/Corpo/Pecas/Coluna/Botoes
@onready var _equipar: Button = $Coluna/Corpo/Pecas/Coluna/Botoes/Equipar
@onready var _consertar: Button = $Coluna/Corpo/Pecas/Coluna/Botoes/Consertar
@onready var _aparencia: Button = $Coluna/Corpo/Pecas/Coluna/Botoes/Aparencia
@onready var _restaurar: Button = $Coluna/Corpo/Pecas/Coluna/Botoes/Restaurar

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	_espacos = JSON.parse_string(FileAccess.get_file_as_string(ESPACOS))
	_cab.fechar.connect(fechar)
	_cab.recursos(["ouro"])
	for b: Button in [_equipar, _consertar, _aparencia, _restaurar]:
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equipar.pressed.connect(func(): _aplicar(_jog.usar_peca_trofeu(espaco, trofeu_sel) if trofeu_sel != "" else _jog.equipar(selecionado)))
	_aparencia.pressed.connect(func(): _aplicar(_jog.definir_visual(espaco, selecionado)))
	_restaurar.pressed.connect(func():
		if _jog.peca_trofeu_em_uso(espaco) != "":
			_aplicar(_jog.usar_peca_trofeu(espaco, ""))
		else:
			_aplicar(_jog.definir_visual(espaco, "")))
	_consertar.pressed.connect(_ao_consertar)
	_retrato.tocar("respirar")
	_jog.mudou.connect(func(_s): if visible: montar())
	mudar_aba("cavaleiro")

func abrir() -> void:
	visible = true
	mudar_aba(aba)

func fechar() -> void:
	visible = false
	fechada.emit()

func mudar_aba(nova: String) -> void:
	aba = nova
	espaco = ""
	selecionado = ""
	trofeu_sel = ""
	_retrato.visible = aba == "cavaleiro"
	_retrato_cavalo.visible = aba == "cavalo"
	montar()

## Espaços da aba que têm alguma peça no jogo (modelo ou troféu); os outros
## ficam guardados em espacos.json até ganharem peças.
static func espacos_com_peca(lista: Array) -> Array:
	var d: Dictionary = Balanceamento.ler("itens")
	var com := {}
	for grupo in ["modelos", "pecas_trofeu"]:
		for id: String in d.get(grupo, {}):
			if d[grupo][id] is Dictionary:  # pula as notas
				com[str(d[grupo][id]["espaco"])] = true
	return lista.filter(func(e): return com.has(e["espaco"]))

## Remonta os espaços e o personagem a partir dos dados do jogador.
func montar() -> void:
	_cab.titulo = tr("EQUIP_TITULO")
	_equipar.text = tr("EQUIP_EQUIPAR")
	_aparencia.text = tr("EQUIP_SO_APARENCIA")
	_restaurar.text = tr("EQUIP_RESTAURAR_APARENCIA")
	Ui.abas(_abas, ["cavaleiro", "cavalo"].map(func(a): return [a, tr("EQUIP_ABA_" + a.to_upper())]), aba, mudar_aba)
	for col in [_esquerda, _direita]:
		Ui.limpar(col)
	_botoes_espaco.clear()
	for e: Dictionary in espacos_com_peca(_espacos[aba]):
		(_esquerda if e["lado"] == "esquerda" else _direita).add_child(_espaco_de(str(e["espaco"])))
	_bandeira.texture = GeradorBrasao.textura(AparenciaJogador.brasao(_jog), Vector2i(66, 86), true)
	_vestir_previa({})
	if espaco != "":
		_montar_lista()
	else:
		_montar_resumo()

## Quadro de um espaço com a peça em uso dentro e o nome embaixo.
func _espaco_de(nome: String) -> Control:
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var it := _jog.equipado(nome)
	var peca := tr("EQUIP_VAZIO") if it.is_empty() else tr("ITEM_" + str(it["modelo"]).to_upper())
	var tf := _jog.peca_trofeu_em_uso(nome)
	if tf != "":
		peca = "%s (%s)" % [tr("ITEM_" + tf.to_upper()), tr("EQUIP_PECA_TROFEU")]
	var v := Ui.coluna(0, false)
	var raridade := "lendario" if tf != "" else ("vazio" if it.is_empty() else str(modelos[it["modelo"]]["raridade"]))
	var tex: Texture2D = null
	if not it.is_empty():
		tex = ArteUi.icone_item(it["modelo"])
	var b := Ui.quadro_toque(tex if tf == "" else ArteUi.textura("icone_taca"), raridade, LADO_ESPACO, nome == espaco)
	b.name = nome
	b.tooltip_text = "%s\n%s" % [tr("ESPACO_" + nome.to_upper()), peca]
	b.pressed.connect(func(): abrir_espaco(nome))
	if not it.is_empty():
		_marcas_da_peca(b, it, false)
	v.add_child(b)
	var l := Ui.rotulo(tr("ESPACO_" + nome.to_upper()), "Destaque" if nome == espaco else "Suave", false)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = 108
	v.add_child(l)
	_botoes_espaco[nome] = b
	return v

## Nível (+3) embaixo, certo no canto da peça em uso e martelo na gasta.
func _marcas_da_peca(b: Button, it: Dictionary, em_uso: bool) -> void:
	if int(it.get("nivel", 0)) > 0:
		var n := Ui.rotulo("+%d" % int(it["nivel"]), "Destaque", false)
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		n.add_theme_constant_override("outline_size", 6)
		n.add_theme_color_override("font_outline_color", Color("160c0b"))
		n.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 6)
		n.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		n.grow_vertical = Control.GROW_DIRECTION_BEGIN
		b.add_child(n)
	if em_uso:
		Ui.canto(b, "certo", Control.PRESET_TOP_RIGHT)
	if _jog.estagio_dano(it["id"]) > 0:
		Ui.canto(b, "martelo", Control.PRESET_TOP_LEFT)

## Sem espaço escolhido: o cavaleiro (ou o cavalo) em números.
func _montar_resumo() -> void:
	_titulo_pecas.text = tr("EQUIP_RESUMO_" + aba.to_upper())
	_rolagem.visible = false
	_botoes.visible = false
	Ui.limpar(_detalhes)
	var poder := Ui.linha(8)
	poder.add_child(Ui.chip("lancas", tr("LIGA_SEU_PODER").format({"n": _jog.poder_jogador()})))
	_detalhes.add_child(poder)
	if aba == "cavaleiro":
		var soma := {}
		for esp: String in _jog.estado["equipamento"]:
			var st := _jog.status_do_item(_jog.estado["equipamento"][esp])
			for k: String in st:
				if int(st[k]) != 0:
					soma[k] = int(soma.get(k, 0)) + int(st[k])
		_detalhes.add_child(Ui.secao(tr("EQUIP_SOMA")))
		_detalhes.add_child(Ui.status(soma))
		var ef := _jog.efeito_conjuntos()
		for conj: String in ef.get("contagem", {}):
			var n := int(ef["contagem"][conj])
			if n < 2 or conj == "":
				continue
			var total := int(ef["total"].get(conj, n)) if ef.get("total") is Dictionary else n
			_detalhes.add_child(Ui.secao(tr("EQUIP_BONUS_CONJUNTO").format({"conjunto": tr("CONJUNTO_" + conj.to_upper()), "n": n, "total": total})))
			var b2: Dictionary = Balanceamento.ler("itens")["conjuntos"][conj].get("bonus_2", {})
			var f := Ui.linha(6)
			for k: String in b2:
				f.add_child(Ui.chip(Ui.ICONES.get(k, "estrela"), "%s +%d" % [tr("ATRIBUTO_" + k.to_upper()), int(b2[k])]))
			_detalhes.add_child(f)
	else:
		var atr: Dictionary = _jog.cavalo_ativo().get("atributos", {})
		for k: String in ["velocidade", "folego", "temperamento", "vinculo"]:
			if not atr.has(k):
				continue
			var l := Ui.linha(8)
			l.add_child(Ui.icone(Ui.ICONES[k]))
			var nome := Ui.rotulo(tr("ATRIBUTO_" + k.to_upper()), "", false)
			nome.custom_minimum_size.x = 150
			l.add_child(nome)
			l.add_child(Ui.barra(int(atr[k]), int(Balanceamento.ler("treino")["teto_atributo"]), str(int(atr[k])), "", 26))
			_detalhes.add_child(l)
	_detalhes.add_child(Ui.rotulo(tr("EQUIP_TOQUE_ESPACO"), "Suave"))

## Abre a lista de peças do espaço, já na peça em uso.
func abrir_espaco(nome: String) -> void:
	espaco = nome
	selecionado = ""
	trofeu_sel = ""
	montar()

func _em_uso() -> String:
	return str(_jog.estado["equipamento"].get(espaco, ""))

func _montar_lista() -> void:
	_rolagem.visible = true
	Ui.limpar(_lista)
	_titulo_pecas.text = tr("ESPACO_" + espaco.to_upper())
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var raridades: Array = Ui.CORES_RARIDADE.keys()
	var equipado_id := _em_uso()
	if selecionado == "" and trofeu_sel == "":
		selecionado = equipado_id
	var pecas := _jog.itens().filter(func(it): return modelos.get(it["modelo"], {}).get("espaco", "") == espaco)
	pecas.sort_custom(func(a, b):
		if (a["id"] == equipado_id) != (b["id"] == equipado_id):
			return a["id"] == equipado_id
		return raridades.find(modelos[a["modelo"]]["raridade"]) > raridades.find(modelos[b["modelo"]]["raridade"]))
	var trofeus := pecas_trofeu_do_espaco(espaco)
	if pecas.is_empty() and trofeus.is_empty():
		_lista.add_child(Ui.rotulo(tr("EQUIP_SEM_PECAS"), "Suave"))
	for it: Dictionary in pecas:
		var b := Ui.quadro_toque(ArteUi.icone_item(it["modelo"]), modelos[it["modelo"]]["raridade"], LADO_PECA, it["id"] == selecionado)
		b.tooltip_text = tr("ITEM_" + str(it["modelo"]).to_upper())
		_marcas_da_peca(b, it, it["id"] == equipado_id)
		b.pressed.connect(func(): selecionar(it["id"]))
		_lista.add_child(b)
	var em_uso := _jog.peca_trofeu_em_uso(espaco)
	for id: String in trofeus:
		var b := Ui.quadro_toque(ArteUi.textura("icone_taca"), "lendario", LADO_PECA, id == trofeu_sel)
		b.name = id
		b.tooltip_text = "%s (%s)" % [tr("ITEM_" + id.to_upper()), tr("EQUIP_PECA_TROFEU")]
		if id == em_uso:
			Ui.canto(b, "certo", Control.PRESET_TOP_RIGHT)
		b.pressed.connect(func(): selecionar_trofeu(id))
		_lista.add_child(b)
	_atualizar_detalhes()

## Peças de troféu já conquistadas que vão no espaço.
func pecas_trofeu_do_espaco(nome: String) -> Array:
	var defs: Dictionary = Balanceamento.ler("itens").get("pecas_trofeu", {})
	return _jog.pecas_trofeu().filter(func(id): return str(defs.get(id, {}).get("espaco", "")) == nome)

## Pré-visualiza a peça de troféu (só aparência).
func selecionar_trofeu(id: String) -> void:
	selecionado = ""
	trofeu_sel = id
	_montar_lista()
	var def: Dictionary = Balanceamento.ler("itens")["pecas_trofeu"][id]
	_vestir_previa({espaco: str(def["visual"])})

## Pré-visualiza a peça no personagem e mostra os detalhes.
func selecionar(id: String) -> void:
	selecionado = id
	trofeu_sel = ""
	_montar_lista()
	var visual: String = Balanceamento.ler("itens")["modelos"][_jog.item(id)["modelo"]]["visual"]
	_vestir_previa({espaco: visual})

func _atualizar_detalhes() -> void:
	Ui.limpar(_detalhes)
	_botoes.visible = true
	var em_uso := _em_uso()
	_equipar.visible = trofeu_sel != "" and _jog.peca_trofeu_em_uso(espaco) != trofeu_sel or selecionado != "" and selecionado != em_uso
	_equipar.disabled = false
	_aparencia.visible = selecionado != "" and selecionado != em_uso
	_restaurar.visible = _jog.estado["visual"].has(espaco) or _jog.peca_trofeu_em_uso(espaco) != ""
	_atualizar_conserto()
	if _avisar != "":
		_detalhes.add_child(Ui.rotulo(_avisar, "Erro"))
		_avisar = ""
	if trofeu_sel != "":
		var def: Dictionary = Balanceamento.ler("itens")["pecas_trofeu"][trofeu_sel]
		_nome_da_peca(tr("ITEM_" + trofeu_sel.to_upper()), "lendario")
		_detalhes.add_child(Ui.rotulo("%s · %s" % [tr("RIVAL_" + str(def["campeao"]).to_upper()), tr("EQUIP_SO_VISUAL")], "Suave"))
		return
	if selecionado == "":
		_detalhes.add_child(Ui.rotulo(tr("EQUIP_TOQUE_UMA_PECA"), "Suave"))
		return
	var it := _jog.item(selecionado)
	var m: Dictionary = Balanceamento.ler("itens")["modelos"][it["modelo"]]
	var nivel := int(it.get("nivel", 0))
	_nome_da_peca(tr("ITEM_" + str(it["modelo"]).to_upper()) + (" +%d" % nivel if nivel > 0 else ""), m["raridade"])
	var sub: Array[String] = [tr("RARIDADE_" + str(m["raridade"]).to_upper())]
	if str(m.get("conjunto", "")) != "":  # peça avulsa não tem linha de conjunto
		sub.append(tr("EQUIP_CONJUNTO").format({"conjunto": tr("CONJUNTO_" + str(m["conjunto"]).to_upper()),
			"n": _pecas_do_conjunto_equipadas(str(m["conjunto"]))}))
	_detalhes.add_child(Ui.rotulo(" · ".join(sub), "Suave"))
	var st := _jog.status_do_item(selecionado)
	if not st.is_empty():
		_detalhes.add_child(Ui.status(st, _jog.status_do_item(em_uso), selecionado != em_uso and em_uso != ""))
	var maximo := int(m["durabilidade_max"])
	if maximo > 0:
		var d := int(it["durabilidade"])
		var e := _jog.estagio_dano(selecionado)
		var texto := tr("EQUIP_DURABILIDADE").format({"atual": d, "max": maximo})
		_detalhes.add_child(Ui.barra(d, maximo, texto, "BarraVermelha" if d == 0 or e >= 2 else ("" if e == 1 else "BarraVerde"), 26))
		if d == 0:
			_detalhes.add_child(Ui.rotulo(tr("DANO_QUEBRADA"), "Erro"))

func _nome_da_peca(texto: String, raridade: String) -> void:
	var l := Ui.rotulo(texto)
	l.add_theme_color_override("font_color", Ui.CORES_RARIDADE.get(raridade, Color.WHITE))
	_detalhes.add_child(l)

## Todo o texto dos detalhes, uma linha por informação (testes e leitor de tela).
func texto_detalhes() -> String:
	var partes: Array[String] = []
	for l: Label in _detalhes.find_children("*", "Label", true, false):
		partes.append(l.text)
	return "\n".join(partes)

## Botão de conserto: custo; em conserto, o tempo; pronto, concluir. Só aparece
## para peça gasta.
func _atualizar_conserto() -> void:
	_consertar.visible = false
	if selecionado == "":
		return
	var t := _jog.item_em_conserto(selecionado)
	if not t.is_empty():
		var pronto := ServicoTempo.pronto(int(t["termina_em"]))
		_consertar.visible = true
		_consertar.disabled = not pronto
		_consertar.text = tr("CONSERTO_CONCLUIR") if pronto else tr("CONSERTO_EM_ANDAMENTO").format(
			{"tempo": Vila.formatar_tempo(ServicoTempo.restante(int(t["termina_em"])))})
		return
	var p := _jog.pode_consertar(selecionado)
	_consertar.disabled = not p["ok"]
	if p.has("ouro"):
		_consertar.visible = true
		_consertar.text = tr("CONSERTO_CURTO").format({"ouro": p["ouro"], "qtd": p["quantidade"],
			"material": tr("MATERIAL_" + str(p["material"]).to_upper()), "tempo": Vila.formatar_tempo(_jog.duracao_timer(int(p["segundos"])))})

func _ao_consertar() -> void:
	var t := _jog.item_em_conserto(selecionado)
	var id := selecionado
	var r := _jog.concluir_timer(t["id"]) if not t.is_empty() else _jog.consertar(selecionado)
	_aplicar(r)
	if r["ok"]:
		selecionar(id)

func _pecas_do_conjunto_equipadas(conjunto: String) -> int:
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var n := 0
	for esp: String in _jog.estado["equipamento"]:
		var it := _jog.item(_jog.estado["equipamento"][esp])
		if not it.is_empty() and str(modelos[it["modelo"]].get("conjunto", "")) == conjunto:
			n += 1
	return n

## Veste o retrato com o visual do jogador mais `troca` (pré-visualização).
func _vestir_previa(troca: Dictionary) -> void:
	AparenciaJogador.vestir_camadas(_retrato, _jog)
	_retrato.vestir(troca)
	AparenciaJogador.vestir_cavalo(_retrato_cavalo, _jog, troca)

func _aplicar(r: Dictionary) -> void:
	if not r["ok"]:
		_avisar = tr("ERRO_" + str(r["erro"]).to_upper())
		_atualizar_detalhes()
		return
	selecionado = ""
	trofeu_sel = ""
	montar()
