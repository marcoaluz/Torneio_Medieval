class_name Ui
## Peças comuns das telas, para todas falarem a mesma língua: cartão, etiqueta
## com ícone (chip), quadro da peça com a cor da raridade, barra com texto,
## estrelas, abas e botões por cor. O visual vem do tema (tools/gerar_tema.py)
## e da arte de game/art/ui/ (tools/desenhar_ui.py); aqui não há cor de botão
## nem texto. Tudo que entra em lista deixa o arrasto passar para a rolagem.

const OURO := Color("ffd86b")
const SUAVE := Color("bfa98c")
const CORES_RARIDADE := {"comum": Color("d3c8ba"), "incomum": Color("9ade74"), "raro": Color("86bdf5"),
	"epico": Color("cf9cf2"), "lendario": Color("ffc964")}
## Chave de recompensa ou material -> ícone de game/art/ui/icone_<nome>.png.
const ICONES := {"ouro": "ouro", "gemas": "gema", "xp": "xp", "fragmentos": "fragmentos", "chaves": "chave", "bau": "bau",
	"projeto": "projeto", "renome": "renome", "sucata": "sucata", "lingote_ferro": "ferro", "lingote_aco": "aco",
	"couro": "couro", "tecido_nobre": "tecido_nobre", "ornamento": "ornamento", "honra": "ordem", "pontos": "taca",
	"forca": "forca", "precisao": "alvo", "equilibrio": "equilibrio", "velocidade": "velocidade", "folego": "folego",
	"temperamento": "temperamento", "vinculo": "coracao",
	"defesa": "escudo", "bloqueio_milesimos": "escudo", "poder": "lancas"}

## Esvazia uma lista agora (sem deixar os antigos um quadro a mais na tela).
static func limpar(no: Node) -> void:
	for c in no.get_children():
		no.remove_child(c)
		c.queue_free()

static func linha(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_theme_constant_override("separation", sep)
	return h

static func coluna(sep := 4, expandir := true) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	v.add_theme_constant_override("separation", sep)
	if expandir:
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return v

## Variações do tema: "Titulo", "Destaque", "Suave", "Certo", "Erro".
static func rotulo(texto: String, variacao := "", quebra := true) -> Label:
	var l := Label.new()
	l.text = texto
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	if variacao != "":
		l.theme_type_variation = variacao
	if quebra:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

## Variações: "" (madeira), "BotaoVerde", "BotaoOuro", "BotaoVermelho".
static func botao(texto: String, variacao := "", nome_icone := "", acao := Callable()) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.text = texto
	b.custom_minimum_size = Vector2(64, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if variacao != "":
		b.theme_type_variation = variacao
	if nome_icone != "":
		b.icon = ArteUi.textura("icone_" + nome_icone)
	if acao.is_valid():
		b.pressed.connect(acao)
	return b

static func icone(nome: String, lado := 26) -> TextureRect:
	return imagem(ArteUi.textura("icone_" + nome), lado)

## Textura inteira dentro de um quadrado de `lado` px, sem borrar.
static func imagem(tex: Texture2D, lado := 26) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	if tex:
		t.material = ArteUi.material_da_casa(tex)
	t.custom_minimum_size = Vector2(lado, lado)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_PASS
	return t

## Estados: "" (normal), "Destaque", "Pronto", "Apagado".
static func cartao(estado := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Cartao" + estado
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p

## Etiqueta com ícone e número (recurso, prêmio, custo).
static func chip(nome_icone: String, texto: String, variacao := "") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Chip"
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := linha(5)
	p.add_child(h)
	if nome_icone != "":
		h.add_child(icone(nome_icone))
	if texto != "":
		var l := rotulo(texto, variacao, false)
		l.name = "Texto"
		h.add_child(l)
	return p

## Fita vermelha pequena ("Novo", "3").
static func selo(texto: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "Selo"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.add_child(rotulo(texto, "", false))
	return p

## Etiquetas de uma recompensa ou de um conteúdo de loja ({ouro, xp, bau...}).
static func recompensa(r: Dictionary) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: String in r:
		match k:
			"bau": f.add_child(chip("bau", TranslationServer.translate("BAU_" + str(r[k]).to_upper())))
			"projeto": f.add_child(chip("projeto", TranslationServer.translate("UI_PROJETO")))
			_:
				if ICONES.has(k) and (r[k] is int or r[k] is float) and int(r[k]) != 0:
					f.add_child(chip(ICONES[k], "+%d" % int(r[k])))
	return f

## Custo com o que o jogador tem: vermelho quando falta. custo/tem = {ouro: n, couro: n...}.
static func custo(c: Dictionary, tem: Dictionary) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for k: String in c:
		if int(c[k]) <= 0:
			continue
		var falta := int(tem.get(k, 0)) < int(c[k])
		var texto := str(int(c[k])) if k == "ouro" else "%d/%d" % [int(tem.get(k, 0)), int(c[k])]
		f.add_child(chip(ICONES.get(k, "sucata"), texto, "Erro" if falta else ""))
	return f

## Status de uma peça, um por etiqueta; com `atual` (a peça em uso), mostra a
## diferença ao lado, verde se sobe e vermelha se desce.
static func status(st: Dictionary, atual := {}, comparar := false) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var chaves := st.keys()
	if comparar:
		for k: String in atual:
			if not chaves.has(k):
				chaves.append(k)
	for k: String in chaves:
		var v := int(st.get(k, 0))
		var c := chip(ICONES.get(k, "estrela"), texto_status(k, v))
		var dif := v - int(atual.get(k, 0))
		if comparar and dif != 0:
			c.get_child(0).add_child(rotulo("(%s%s)" % ["+" if dif > 0 else "−", _valor(k, absi(dif))], "Certo" if dif > 0 else "Erro", false))
		f.add_child(c)
	return f

static func texto_status(k: String, v: int) -> String:
	return TranslationServer.translate("STATUS_" + k.to_upper()).format({"v": _valor(k, v)})

## Milésimos aparecem em porcentagem (20 -> 2; 25 -> 2,5 conforme o idioma).
static func _valor(k: String, v: int) -> String:
	if not k.ends_with("_milesimos"):
		return str(v)
	var s := str(v / 10.0) if v % 10 != 0 else str(v / 10)
	return s.replace(".", ",") if TranslationServer.get_locale().begins_with("pt") else s

## Quadro quadrado com a cor da raridade e a figura dentro.
static func quadro(tex: Texture2D, raridade := "vazio", lado := 64) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.custom_minimum_size = Vector2(lado, lado)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_theme_stylebox_override("panel", caixa_raridade(raridade))
	if tex:
		p.add_child(imagem(tex, lado - 14))
	return p

## Botão quadrado com a moldura da raridade e a figura no centro.
static func quadro_toque(tex: Texture2D, raridade: String, lado: int, ativo := false) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(lado, lado)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var caixa := caixa_raridade(raridade)
	for estado in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(estado, caixa)
	if tex:
		var i := imagem(tex, lado - 16)
		i.mouse_filter = Control.MOUSE_FILTER_IGNORE
		i.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		b.add_child(i)
	if ativo:
		var aro := Panel.new()
		aro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = OURO
		s.set_border_width_all(3)
		aro.add_theme_stylebox_override("panel", s)
		aro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b.add_child(aro)
	return b

## Ícone pequeno num canto do quadro (certo, martelo).
static func canto(b: Button, nome_icone: String, onde: int) -> void:
	var i := icone(nome_icone, 24)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# O tamanho mínimo chega depois da posição: à direita ou embaixo, cresce para dentro.
	if onde in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		i.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	if onde in [Control.PRESET_BOTTOM_LEFT, Control.PRESET_BOTTOM_RIGHT]:
		i.grow_vertical = Control.GROW_DIRECTION_BEGIN
	i.set_anchors_and_offsets_preset(onde, Control.PRESET_MODE_MINSIZE, 4)
	b.add_child(i)

static func caixa_raridade(raridade: String) -> StyleBoxTexture:
	return ArteUi.caixa("quadro_" + (raridade if CORES_RARIDADE.has(raridade) else "vazio"), Vector2(6, 6), -1, false, true)

## Barra de progresso com o texto no meio. Tipos: "", "BarraVerde", "BarraAzul", "BarraVermelha".
static func barra(valor: float, maximo: float, texto := "", tipo := "", altura := 24) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = Vector2(80, altura)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if tipo != "":
		b.theme_type_variation = tipo
	b.max_value = maxf(maximo, 1.0)
	b.value = clampf(valor, 0.0, b.max_value)
	if texto != "":
		var l := rotulo(texto, "", false)
		l.name = "Texto"
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color("160c0b"))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		l.offset_top = -4
		l.offset_bottom = 2
		b.add_child(l)
	return b

static func estrelas(n: int, total := 3, lado := 26) -> HBoxContainer:
	var h := linha(1)
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for i in total:
		h.add_child(icone("estrela" if i < n else "estrela_vazia", lado))
	return h

## Título de seção: ícone, texto dourado e um fio até a borda.
static func secao(texto: String, nome_icone := "") -> HBoxContainer:
	var h := linha(8)
	h.custom_minimum_size.y = 34
	if nome_icone != "":
		h.add_child(icone(nome_icone))
	h.add_child(rotulo(texto, "Destaque", false))
	var fio := ColorRect.new()
	fio.color = Color("8a6040", 0.7)
	fio.custom_minimum_size = Vector2(20, 2)
	fio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fio.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fio.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(fio)
	return h

## Refaz as abas em `caixa`. `lista` = [[id, texto, tem_aviso], ...]; ao tocar, `escolher(id)`.
static func abas(caixa: HBoxContainer, lista: Array, atual: String, escolher: Callable) -> void:
	limpar(caixa)
	caixa.add_theme_constant_override("separation", 0)
	for par: Array in lista:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.text = par[1]
		b.theme_type_variation = "AbaAtiva" if par[0] == atual else "Aba"
		b.custom_minimum_size = Vector2(64, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = false
		b.pressed.connect(escolher.bind(par[0]))
		if par.size() > 2 and par[2]:
			b.add_child(marca_aviso())
		caixa.add_child(b)

## Bolinha vermelha com "!" no canto de cima à direita (âncora no pai).
static func marca_aviso() -> PanelContainer:
	var p := selo("!")
	p.name = "Aviso"
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_right = 4
	p.offset_left = 4
	p.offset_top = -4
	p.offset_bottom = -4
	return p

## Aviso no meio de uma lista vazia.
static func vazio(texto: String, nome_icone := "") -> PanelContainer:
	var p := cartao("Apagado")
	var h := linha()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(h)
	if nome_icone != "":
		h.add_child(icone(nome_icone, 40))
	h.add_child(rotulo(texto, "Suave"))
	return p
