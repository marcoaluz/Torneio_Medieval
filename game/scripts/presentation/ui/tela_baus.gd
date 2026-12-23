class_name TelaBaus
extends PanelContainer
## Baús da vila (Pacote 3.14, GDD Baús e itens): os 4 espaços, cada um
## fechado (toque começa a abrir), abrindo (barra com o tempo que falta) ou
## pronto (toque abre); a chave abre na hora. A abertura anima (o baú treme, a
## tampa abre com raios de luz na cor da melhor peça e as peças aparecem uma a
## uma no quadro da raridade; repetida vira fragmentos) e a tela de chances
## mostra as probabilidades de cada baú. Tudo que muda dados passa pelo
## serviço Jogador (depois, pela Edge Function).

var _jog: ServicoJogador
var _acumulado := 0.0
var _tween: Tween
var _raios: RaiosLuz

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _rolagem: ScrollContainer = $Coluna/Rolagem
@onready var _espacos: HBoxContainer = $Coluna/Rolagem/Espacos
@onready var _rolagem_chances: ScrollContainer = $Coluna/Chances
@onready var _chances: VBoxContainer = $Coluna/Chances/Lista
@onready var _mensagem: Label = $Coluna/Mensagem
@onready var _anuncio_bau: Button = $Coluna/Botoes/AnuncioBau
@onready var _ver_chances: Button = $Coluna/Botoes/VerChances
@onready var _abertura: Control = $Abertura
@onready var _bau: TextureRect = $Abertura/Bau
@onready var _itens: HBoxContainer = $Abertura/Itens
@onready var _ganho: HBoxContainer = $Abertura/Ganho
@onready var _continuar: Button = $Abertura/Continuar

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_abertura.visible = false
	_cab.fechar.connect(func(): visible = false)
	_cab.recursos(["chaves", "fragmentos"])
	_anuncio_bau.pressed.connect(func(): _anuncio("bau_madeira_extra", ""))
	_ver_chances.toggle_mode = true
	_ver_chances.toggled.connect(func(_on: bool): montar())
	_continuar.pressed.connect(func(): _abertura.visible = false; montar())
	_raios = RaiosLuz.new()
	_raios.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_raios.position = Vector2(0, 130)
	$Abertura/Centro.add_child(_raios)
	_jog.mudou.connect(func(_s): if visible and not _abertura.visible: montar())

func abrir() -> void:
	visible = true
	_abertura.visible = false
	_mensagem.text = ""
	montar()

func _process(delta: float) -> void:
	if not visible:
		return
	_acumulado += delta
	if _acumulado >= 1.0:
		_acumulado = 0.0
		if not _abertura.visible and not _ver_chances.button_pressed:
			montar()

func montar() -> void:
	var chances := _ver_chances.button_pressed
	_cab.titulo = tr("BAUS_TITULO")
	_continuar.text = tr("BAUS_CONTINUAR")
	_mensagem.visible = _mensagem.text != ""
	_rolagem.visible = not chances
	_rolagem_chances.visible = chances
	# Baú de madeira extra por anúncio (opcional; VIP ganha sem assistir).
	_anuncio_bau.text = TelaBaus.texto_anuncio(_jog, "ANUNCIO_BAU")
	_anuncio_bau.visible = _jog.pode_recompensa_anuncio("bau_madeira_extra")["ok"] and not chances
	_ver_chances.text = tr("BAUS_VOLTAR") if chances else tr("BAUS_PROBABILIDADES")
	if chances:
		_montar_chances()
		return
	Ui.limpar(_espacos)
	var baus := _jog.baus()
	for i in int(_jog.cfg_baus()["espacos"]):
		_espacos.add_child(_espaco(baus[i] if i < baus.size() else {}))

## Um dos espaços: baú, situação e o que dá para fazer com ele.
func _espaco(bau: Dictionary) -> PanelContainer:
	var pronto: bool = not bau.is_empty() and _jog.bau_pronto(bau["id"])
	var abrindo: bool = not bau.is_empty() and int(bau["abre_em"]) > 0 and not pronto
	var c := Ui.cartao("Apagado" if bau.is_empty() else ("Pronto" if pronto else ("Destaque" if abrindo else "")))
	var v := Ui.coluna(6)
	v.size_flags_vertical = Control.SIZE_FILL
	c.add_child(v)
	var nome := Ui.rotulo(tr("BAUS_VAZIO") if bau.is_empty() else tr("BAU_" + str(bau["tipo"]).to_upper()), "Suave" if bau.is_empty() else "")
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nome)
	var arte := Ui.imagem(_arte_bau("madeira" if bau.is_empty() else bau["tipo"], pronto), 128)
	arte.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(arte)
	if bau.is_empty():
		arte.modulate = Color(0, 0, 0, 0.35)
		var dica := Ui.rotulo(tr("BAUS_VAZIO_DICA"), "Suave")
		dica.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(dica)
		return c
	nome.add_theme_color_override("font_color", _cor_bau(bau["tipo"]).lightened(0.35))
	var id: String = bau["id"]
	var total := _jog.duracao_timer(int(_jog.cfg_baus()["tipos"][bau["tipo"]]["segundos"]))
	if pronto:
		var b := Ui.botao(tr("BAUS_ABRIR"), "BotaoVerde", "", func(): abrir_bau(id, false))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(b)
		return c
	if abrindo:
		var resta := ServicoTempo.restante(int(bau["abre_em"]))
		v.add_child(Ui.barra(total - resta, total, Vila.formatar_tempo(resta), "", 28))
		v.add_child(_largo(Ui.botao(str(_jog.custo_pular(resta)), "BotaoOuro", "gema", func(): _resposta(_jog.pular_com_gemas(id)))))
		if _jog.pode_recompensa_anuncio("cortar_timer", id)["ok"]:
			v.add_child(_largo(Ui.botao(TelaBaus.texto_anuncio(_jog, "ANUNCIO_CORTAR"), "", "", func(): _anuncio("cortar_timer", id))))
	else:
		var tempo := Ui.linha(5)
		tempo.alignment = BoxContainer.ALIGNMENT_CENTER
		tempo.add_child(Ui.icone("relogio"))
		tempo.add_child(Ui.rotulo(Vila.formatar_tempo(total), "Suave", false))
		v.add_child(tempo)
		var ocupado := not _jog.bau_abrindo().is_empty()
		var b := _largo(Ui.botao(tr("BAUS_NA_FILA") if ocupado else tr("BAUS_COMECAR"), "" if ocupado else "BotaoVerde", "", func(): _resposta(_jog.comecar_abrir(id))))
		b.disabled = ocupado
		v.add_child(b)
	if _jog.chaves() > 0:
		v.add_child(_largo(Ui.botao(tr("BAUS_USAR_CHAVE"), "BotaoOuro", "chave", func(): abrir_bau(id, true))))
	return c

func _largo(b: Button) -> Button:
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return b

## Chances de cada baú (GDD: sempre visíveis): tempo, peças, ouro e a chance
## de cada raridade na cor dela.
func _montar_chances() -> void:
	Ui.limpar(_chances)
	var cfg := _jog.cfg_baus()
	for tipo: String in cfg["tipos"]:
		var t: Dictionary = cfg["tipos"][tipo]
		var c := Ui.cartao()
		_chances.add_child(c)
		var l := Ui.linha(12)
		c.add_child(l)
		l.add_child(Ui.imagem(_arte_bau(tipo, false), 64))
		var v := Ui.coluna(6)
		l.add_child(v)
		v.add_child(Ui.rotulo(tr("BAUS_PROB_LINHA").format({"bau": tr("BAU_" + tipo.to_upper()), "tempo": Vila.formatar_tempo(int(t["segundos"])),
			"itens": int(t["itens"]), "ouro_min": int(t["ouro"][0]), "ouro_max": int(t["ouro"][1])})))
		var f := HFlowContainer.new()
		f.mouse_filter = Control.MOUSE_FILTER_PASS
		v.add_child(f)
		var p := RegraBau.probabilidades(tipo, cfg)
		for rar: String in p:
			var ch := Ui.chip("", "%s %s%%" % [tr("RARIDADE_" + rar.to_upper()), str(p[rar])])
			(ch.find_child("Texto", true, false) as Label).add_theme_color_override("font_color", Ui.CORES_RARIDADE.get(rar, Color.WHITE))
			f.add_child(ch)
	_chances.add_child(Ui.rotulo(tr("BAUS_GARANTIA").format({"n": int(cfg["garantia_raro_a_cada"])}), "Destaque"))
	_chances.add_child(Ui.rotulo(tr("BAUS_REPETIDAS").format({"n": int(cfg["fragmentos_por_repetida"])}), "Suave"))

## Abre de verdade (pelo serviço) e mostra a animação com o resultado.
func abrir_bau(id: String, com_chave: bool) -> void:
	var r := _jog.abrir_bau(id, com_chave)
	if not r["ok"]:
		_resposta(r)
		return
	mostrar_abertura(r)

func mostrar_abertura(r: Dictionary) -> void:
	_abertura.visible = true
	_continuar.visible = false
	Ui.limpar(_ganho)
	Ui.limpar(_itens)
	_bau.texture = _arte_bau(r["tipo"], false)
	_bau.pivot_offset = Vector2(_bau.size.x / 2, _bau.size.y * 0.8)
	_bau.rotation_degrees = 0.0
	_bau.scale = Vector2.ONE
	var ordem: Array = Ui.CORES_RARIDADE.keys()
	var melhor := 0
	for it: Dictionary in r["itens"]:
		melhor = maxi(melhor, ordem.find(it["raridade"]))
	_raios.cor = Ui.CORES_RARIDADE[ordem[melhor]]
	_raios.scale = Vector2.ZERO
	if _tween:
		_tween.kill()
	_tween = create_tween()
	# O baú treme, a tampa abre e as peças saltam uma a uma.
	for k in 6:
		_tween.tween_property(_bau, "rotation_degrees", (4.0 + k) if k % 2 == 0 else -(4.0 + k), 0.06)
	_tween.tween_property(_bau, "rotation_degrees", 0.0, 0.05)
	_tween.tween_callback(func(): _bau.texture = _arte_bau(r["tipo"], true))
	_tween.tween_property(_bau, "scale", Vector2(1.2, 1.2), 0.08)
	_tween.parallel().tween_property(_raios, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_bau, "scale", Vector2.ONE, 0.12)
	for it: Dictionary in r["itens"]:
		var cartao := _cartao(it)
		cartao.scale = Vector2.ZERO
		_itens.add_child(cartao)
		_tween.tween_property(cartao, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(func():
		_ganho.add_child(Ui.chip("ouro", "+%d" % int(r["ouro"])))
		if int(r["fragmentos"]) > 0:
			_ganho.add_child(Ui.chip("fragmentos", "+%d" % int(r["fragmentos"])))
		_continuar.visible = true)

## Arte do baú (game/art/sprites/baus/), fechado ou aberto; null sem arte.
static func _arte_bau(tipo: String, aberto: bool) -> Texture2D:
	var arq := "res://game/art/sprites/baus/bau_%s%s.png" % [tipo, "_aberto" if aberto else ""]
	return load(arq) if ResourceLoader.exists(arq) else null

## Texto das chances de cada baú (mesmo conteúdo dos cartões, para teste e leitor).
func texto_probabilidades() -> String:
	var cfg := _jog.cfg_baus()
	var linhas: Array[String] = []
	for tipo: String in cfg["tipos"]:
		var t: Dictionary = cfg["tipos"][tipo]
		var partes: Array[String] = []
		var p := RegraBau.probabilidades(tipo, cfg)
		for rar: String in p:
			partes.append("%s %s%%" % [tr("RARIDADE_" + rar.to_upper()), str(p[rar])])
		linhas.append(tr("BAUS_PROB_LINHA").format({"bau": tr("BAU_" + tipo.to_upper()), "tempo": Vila.formatar_tempo(int(t["segundos"])),
			"itens": int(t["itens"]), "ouro_min": int(t["ouro"][0]), "ouro_max": int(t["ouro"][1])}) + "\n   " + ", ".join(partes))
	linhas.append(tr("BAUS_GARANTIA").format({"n": int(cfg["garantia_raro_a_cada"])}))
	linhas.append(tr("BAUS_REPETIDAS").format({"n": int(cfg["fragmentos_por_repetida"])}))
	return "\n".join(linhas)

func _cartao(it: Dictionary) -> Control:
	var cor: Color = Ui.CORES_RARIDADE.get(it["raridade"], Color.WHITE)
	var painel := Ui.cartao()
	painel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	painel.custom_minimum_size = Vector2(158, 0)
	painel.pivot_offset = Vector2(79, 90)
	var v := Ui.coluna(4)
	painel.add_child(v)
	v.add_child(Ui.quadro(ArteUi.icone_item(str(it["modelo"])), it["raridade"], 76))
	var nome := Ui.rotulo(tr("ITEM_" + str(it["modelo"]).to_upper()))
	nome.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nome.add_theme_color_override("font_color", cor)
	v.add_child(nome)
	if it["repetida"]:
		var ch := Ui.chip("fragmentos", "+%d" % int(_jog.cfg_baus()["fragmentos_por_repetida"]))
		ch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ch)
	else:
		var s := Ui.selo(tr("BAUS_NOVA"))
		s.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(s)
	return painel

static func cor_raridade(raridade: String) -> Color:
	return Color(Balanceamento.ler("itens").get("cores_raridade", {}).get(raridade, "ffffff"))

func _cor_bau(tipo: String) -> Color:
	return Color(Balanceamento.ler("itens").get("cores_bau", {}).get(tipo, "8a5a2b"))

## Pede um benefício de anúncio (o autoload mostra; VIP não assiste).
func _anuncio(tipo: String, alvo: String) -> void:
	var an := get_node_or_null("/root/Anuncios") as ServicoAnuncios
	if an == null:
		return
	var r: Dictionary = await an.assistir(tipo, alvo)
	_resposta(r)

## Texto de um botão de anúncio: "Vídeo: ..." (ou "VIP: ...") com quantos restam hoje.
static func texto_anuncio(jog: ServicoJogador, chave: String) -> String:
	var prefixo: String = TranslationServer.translate("ANUNCIO_VIP" if jog.anuncio_sem_assistir() else "ANUNCIO_VIDEO")
	return "%s %s (%d)" % [prefixo, TranslationServer.translate(chave), jog.anuncios_restantes()]

func _resposta(r: Dictionary) -> void:
	_mensagem.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	montar()
