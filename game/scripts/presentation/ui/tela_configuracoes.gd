class_name TelaConfiguracoes
extends PanelContainer
## Configurações: acessibilidade (Pacote 3.24: idioma, tamanho do texto,
## modo canhoto, vibração) e notificações (3.23: uma chave por tipo e uma que
## desliga todas, lidas de game/data/notificacoes.json; as do servidor
## aparecem marcadas e só valem com o push ligado, NUVEM.md). Cada opção é um
## cartão. Tudo salvo pelo serviço Jogador (com o save, versionado).

var _jog: ServicoJogador
## Exclusão de conta em dois toques: o primeiro pede a confirmação.
var _excluir_confirmando := false
## Apagar progresso, também em dois toques.
var _apagar_confirmando := false

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _mensagem: Label = $Coluna/Mensagem

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(func(): visible = false)
	visibility_changed.connect(func(): if not visible: _apagar_confirmando = false; _excluir_confirmando = false; _mensagem.text = "")

func abrir() -> void:
	visible = true
	montar()

func montar() -> void:
	Ui.limpar(_lista)
	_cab.titulo = tr("CONFIG_TITULO")
	_mensagem.visible = _mensagem.text != ""
	_lista.add_child(Ui.secao(tr("CONFIG_ACESSIBILIDADE"), "config"))
	var a: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OpcoesAcessibilidade.DADOS))
	_escolha(tr("CONFIG_IDIOMA"), "idioma", a["idiomas"], func(v): return tr("IDIOMA_" + (str(v).to_upper() if v != "" else "AUTO")))
	_escolha(tr("CONFIG_TEXTO"), "texto", a["ordem_tamanhos"], func(v): return tr("TEXTO_" + str(v).to_upper()))
	_opcao(tr("CONFIG_CANHOTO"), "canhoto")
	_opcao(tr("CONFIG_VIBRACAO"), "vibracao")
	_opcao(tr("CONFIG_BATERIA"), "economia_bateria")
	_lista.add_child(Ui.secao(tr("CONFIG_SOM"), "raio"))
	for b: String in ServicoAudio.BARRAMENTOS:
		_volume(tr("CONFIG_VOLUME_" + b.to_upper()), "volume_" + b.to_lower())
	_lista.add_child(Ui.secao(tr("CONFIG_NOTIFICACOES"), "missoes"))
	_chave(tr("CONFIG_NOTIF_TODAS"), "todas")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ServicoNotificacoes.DADOS))
	for tipo: String in cfg["ordem"]:
		var nome := tr("CONFIG_NOTIF_" + tipo.to_upper())
		if cfg["tipos"][tipo]["origem"] == "servidor":
			nome += "  " + tr("CONFIG_PELO_SERVIDOR")
		var b := _chave(nome, tipo)
		b.disabled = not _jog.notificacao_ligada("todas")
	_lista.add_child(Ui.secao(tr("CONFIG_PRIVACIDADE"), "cadeado"))
	_opcao(tr("CONFIG_ANUNCIOS_PERSONALIZADOS"), "anuncios_personalizados")
	_botao(tr("CONFIG_VER_POLITICA"), _abrir_politica)
	_lista.add_child(Ui.secao(tr("CONFIG_PROGRESSO"), "relogio"))
	_botao(tr("CONFIG_APAGAR_CONFIRMA") if _apagar_confirmando else tr("CONFIG_APAGAR_PROGRESSO"), apagar_progresso, "BotaoVermelho" if _apagar_confirmando else "")
	if _apagar_confirmando:
		_botao(tr("CONFIG_EXCLUIR_CANCELAR"), func(): _apagar_confirmando = false; montar())
	_botao(tr("CONFIG_EXCLUIR_CONFIRMA") if _excluir_confirmando else tr("CONFIG_EXCLUIR_CONTA"), _excluir, "BotaoVermelho" if _excluir_confirmando else "")
	if _excluir_confirmando:
		_botao(tr("CONFIG_EXCLUIR_CANCELAR"), func(): _excluir_confirmando = false; montar())

func _botao(texto: String, acao: Callable, variacao := "") -> void:
	var b := Ui.botao(texto, variacao, "", acao)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lista.add_child(b)

func _abrir_politica() -> void:
	var t: TelaPrivacidade = load("res://game/scenes/ui/tela_privacidade.tscn").instantiate()
	t.revisao = true
	t.aceita.connect(func(_p): montar())
	add_child(t)

## Primeiro toque pede a confirmação; o segundo apaga a conta no servidor e
## o que há neste aparelho, e volta ao título.
func _excluir() -> void:
	if not _excluir_confirmando:
		_excluir_confirmando = true
		montar()
		return
	_excluir_confirmando = false
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	if nuvem:
		var r := await nuvem.excluir_conta()
		if not r["ok"]:
			_mensagem.text = tr("CONFIG_EXCLUIR_FALHOU")
			montar()
			return
	_jog.apagar_dados_locais()
	visible = false
	var f := get_node_or_null("/root/Fluxo") as FluxoTelas
	if f:
		f.iniciar_jogo()

## Primeiro toque pede a confirmação; o segundo apaga o progresso (aqui e na
## nuvem, guardando as configurações) e volta para a criação do personagem.
func apagar_progresso() -> void:
	if not _apagar_confirmando:
		_apagar_confirmando = true
		montar()
		return
	_apagar_confirmando = false
	visible = false
	var f := get_node_or_null("/root/Fluxo") as FluxoTelas
	if f:
		f.novo_jogo()

## Cartão com o texto à esquerda; devolve a linha para o controle da direita.
func _cartao(texto: String) -> HBoxContainer:
	var c := Ui.cartao()
	_lista.add_child(c)
	var l := Ui.linha()
	c.add_child(l)
	l.add_child(Ui.rotulo(texto))
	return l

func _opcao(texto: String, chave: String) -> void:
	var b := _interruptor(texto)
	b.button_pressed = bool(_jog.config_valor(chave))
	b.toggled.connect(func(on: bool): _jog.definir_config(chave, on))

## Chave liga/desliga na largura do cartão (o texto também liga).
func _interruptor(texto: String) -> CheckButton:
	var c := Ui.cartao()
	_lista.add_child(c)
	var b := CheckButton.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size.y = 64
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = texto
	c.add_child(b)
	return b

## Volume de um barramento (0 a 100). Grava só ao soltar o dedo (cada
## gravação é uma ação no servidor).
func _volume(texto: String, chave: String) -> void:
	var linha := _cartao(texto)
	var valor := Ui.rotulo(str(int(_jog.config_valor(chave))), "Destaque", false)
	valor.custom_minimum_size.x = 44
	valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var s := HSlider.new()
	s.focus_mode = Control.FOCUS_NONE
	s.min_value = 0
	s.max_value = 100
	s.step = 10
	s.custom_minimum_size = Vector2(320, 64)
	s.value = float(_jog.config_valor(chave))
	s.value_changed.connect(func(v: float): valor.text = str(int(v)))
	s.drag_ended.connect(func(mudou: bool): if mudou: _jog.definir_config(chave, int(s.value)))
	linha.add_child(s)
	linha.add_child(valor)

func _escolha(texto: String, chave: String, valores: Array, nome: Callable) -> void:
	var linha := _cartao(texto)
	var o := OptionButton.new()
	o.focus_mode = Control.FOCUS_NONE
	o.custom_minimum_size = Vector2(240, 64)
	for v: Variant in valores:
		o.add_item(nome.call(v))
	o.selected = valores.find(_jog.config_valor(chave))
	o.item_selected.connect(func(i: int):
		_jog.definir_config(chave, valores[i])
		montar.call_deferred())
	linha.add_child(o)

func _chave(texto: String, tipo: String) -> CheckButton:
	var b := _interruptor(texto)
	b.set_meta("notificacao", tipo)
	b.button_pressed = _jog.notificacao_ligada(tipo) if tipo != "todas" else _jog.notificacao_ligada("todas")
	b.toggled.connect(func(on: bool):
		_jog.definir_notificacao(tipo, on)
		montar.call_deferred())
	return b
