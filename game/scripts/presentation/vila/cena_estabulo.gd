class_name CenaEstabulo
extends VBoxContainer
## Cena do estábulo (dentro da TelaTreino quando o prédio é o estábulo): a baia
## desenhada (game/art/sprites/estabulo/fundo.png) com o cavalo ativo do jogador
## na pelagem dele e com as peças do cavalo vestidas por cima (as mesmas
## camadas da justa). Embaixo, os espaços do cavalo (espacos.json > cavalo) e as
## peças do inventário do espaço escolhido, o mesmo inventário da aba Cavalo de
## Equipamentos. Tocar numa peça equipa pelo serviço Jogador; quando o visual
## do cavalo muda, ele reage (bufa, sapateia e dá um pulinho).
## Som (GDD A vila > Som dos prédios): o estábulo não tem som contínuo nem
## ambiente. O cavalo só bufa quando o jogador toca nele (ou troca uma peça),
## uma vez por toque, com uma variação sorteada e no mínimo `intervalo_min_s`
## (2 s, catálogo) entre uma bufada e outra.

signal resultado(r: Dictionary)

const FUNDO := "res://game/art/sprites/estabulo/fundo.png"
const REACAO_S := 0.7

var espaco := "caparacao"  ## espaço com as peças à mostra
var _jog: ServicoJogador
var _espacos: Array = []
var _chave_visual := ""
var _chave_pecas := ""
var _base_cavalo := Vector2.ZERO
var _reacao: Tween

@onready var _palco: Control = $Palco
@onready var _fundo: TextureRect = $Palco/Fundo
@onready var _cavalo: CamadasPersonagem = $Palco/Cavalo
@onready var _botoes_espaco: HBoxContainer = $Espacos
@onready var _pecas: HBoxContainer = $RolagemPecas/Pecas

func _ready() -> void:
	_espacos = TelaEquipamentos.espacos_com_peca(JSON.parse_string(FileAccess.get_file_as_string(TelaEquipamentos.ESPACOS))["cavalo"])
	_base_cavalo = _cavalo.position
	if ResourceLoader.exists(FUNDO):
		_fundo.texture = load(FUNDO)
	_palco.mouse_filter = Control.MOUSE_FILTER_STOP
	_palco.gui_input.connect(_ao_tocar_palco)

func configurar(jog: ServicoJogador) -> void:
	_jog = jog

## Ao abrir: mostra o estado atual sem reagir (a reação é só para a troca feita aqui).
func reiniciar() -> void:
	_chave_visual = ""
	_chave_pecas = ""
	atualizar()

## Chamado pela tela a cada mudança (e a cada segundo): só refaz o que mudou.
func atualizar() -> void:
	if _jog == null:
		return
	var chave := "%s|%s" % [_jog.cavalo_ativo().get("pelagem", ""), JSON.stringify(_jog.visual_das_pecas(), "", true)]
	if chave != _chave_visual:
		var trocou := _chave_visual != ""
		_chave_visual = chave
		AparenciaJogador.vestir_cavalo(_cavalo, _jog)
		if trocou:
			reagir()
	var chave_pecas := "%s|%s|%s|%s" % [espaco, JSON.stringify(_jog.estado["equipamento"], "", true),
		_jog.itens().map(func(it): return "%s:%s" % [it["id"], it.get("nivel", 0)]), TranslationServer.get_locale()]
	if chave_pecas != _chave_pecas:
		_chave_pecas = chave_pecas
		_montar_espacos()
		_montar_pecas()

func escolher_espaco(nome: String) -> void:
	espaco = nome
	atualizar()

## Região do palco que conta como "o cavalo" (o corpo inteiro, de pé).
func area_do_cavalo() -> Rect2:
	return Rect2(_base_cavalo + Vector2(-95, -150) * _cavalo.scale, Vector2(200, 160) * _cavalo.scale)

func _ao_tocar_palco(ev: InputEvent) -> void:
	var pos := Vector2.INF
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		pos = ev.position
	elif ev is InputEventScreenTouch and ev.pressed:
		pos = ev.position
	if pos != Vector2.INF and area_do_cavalo().has_point(pos):
		tocar_no_cavalo()

## Toque no cavalo: bufa uma vez (respeitando o intervalo mínimo do som) e se mexe.
## Devolve se a bufada tocou.
func tocar_no_cavalo() -> bool:
	var tocou := _bufar()
	_mexer()
	return tocou

func _bufar() -> bool:
	var audio := get_node_or_null("/root/Audio") as ServicoAudio
	return audio != null and audio.tocar("cavalo_bufando", 0.0, "estabulo")

## O cavalo reage à troca: bufa, sapateia (alguns quadros do galope) e dá um pulinho.
func reagir() -> void:
	_bufar()
	_mexer()

func _mexer() -> void:
	if reagindo():
		return
	if _reacao and _reacao.is_valid():
		_reacao.kill()
	_cavalo.position = _base_cavalo
	_cavalo.tocar("galope")
	_reacao = create_tween()
	_reacao.tween_property(_cavalo, "position", _base_cavalo + Vector2(0, -6), REACAO_S * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_reacao.tween_property(_cavalo, "position", _base_cavalo, REACAO_S * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_reacao.tween_interval(REACAO_S * 0.5)
	_reacao.tween_callback(func(): _cavalo.tocar("parado"))

func reagindo() -> bool:
	return _reacao != null and _reacao.is_valid() and _reacao.is_running()

## Espaços do cavalo que têm peça no jogo (com um só, a fileira nem aparece).
func _montar_espacos() -> void:
	Ui.limpar(_botoes_espaco)
	_botoes_espaco.visible = _espacos.size() > 1
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	for e: Dictionary in _espacos:
		var nome: String = e["espaco"]
		var it := _jog.equipado(nome)
		var b := Ui.quadro_toque(null if it.is_empty() else ArteUi.icone_item(it["modelo"]),
			"vazio" if it.is_empty() else str(modelos[it["modelo"]]["raridade"]), 66, nome == espaco)
		b.name = nome
		b.tooltip_text = tr("ESPACO_" + nome.to_upper())
		b.pressed.connect(func(): escolher_espaco(nome))
		_botoes_espaco.add_child(b)

## Peças do espaço em quadros com a cor da raridade; a em uso tem o aro dourado.
func _montar_pecas() -> void:
	Ui.limpar(_pecas)
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var equipado_id: String = _jog.estado["equipamento"].get(espaco, "")
	var titulo := Ui.rotulo(tr("ESPACO_" + espaco.to_upper()), "Destaque", false)
	titulo.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pecas.add_child(titulo)
	var lista := _jog.itens().filter(func(it): return modelos.get(it["modelo"], {}).get("espaco", "") == espaco)
	if lista.is_empty():
		_pecas.add_child(Ui.rotulo(tr("EQUIP_SEM_PECAS"), "Suave", false))
	for it: Dictionary in lista:
		var b := Ui.quadro_toque(ArteUi.icone_item(it["modelo"]), modelos[it["modelo"]]["raridade"], 70, it["id"] == equipado_id)
		b.name = str(it["id"])
		b.tooltip_text = tr("ITEM_" + str(it["modelo"]).to_upper())
		if it["id"] == equipado_id:
			Ui.canto(b, "certo", Control.PRESET_TOP_RIGHT)
		b.disabled = it["id"] == equipado_id
		b.pressed.connect(func(): resultado.emit(_jog.equipar(it["id"])))
		_pecas.add_child(b)
