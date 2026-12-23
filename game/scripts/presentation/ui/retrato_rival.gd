class_name RetratoRival
extends Control
## Retrato de um rival (ficha do adversário, duelo do campeão). Com arte,
## mostra game/art/sprites/retratos/{id}_{expressao}.png (cai em
## {id}_neutro); sem arte, a cabeça e os ombros dele vestidos com as peças que
## usa (RetratoCabeca), sobre o campo na cor da casa com o brasão atrás. A
## lista do que falta desenhar está em docs/ARTE_PENDENTE.md.

const PASTA := "res://game/art/sprites/retratos/%s_%s.png"

var _fundo: ColorRect
var _borda: ReferenceRect
var _brasao: TextureRect
var _sprite: TextureRect
var _cabeca: RetratoCabeca

func _init() -> void:
	custom_minimum_size = Vector2(128, 128)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_fundo = ColorRect.new()
	_brasao = _imagem()
	_brasao.modulate = Color(1, 1, 1, 0.4)
	_cabeca = RetratoCabeca.new()
	_sprite = _imagem()
	_borda = ReferenceRect.new()
	_borda.editor_only = false
	_borda.border_width = 3.0
	for c: Control in [_fundo, _brasao, _cabeca, _sprite, _borda]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(c)

func _imagem() -> TextureRect:
	var t := TextureRect.new()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	return t

## Mostra o rival `rv` (como rival_para_justa) com a expressão (neutro,
## debochado, derrotado...). `espelhar`: olha para a esquerda.
func mostrar(rv: Dictionary, expressao: String, espelhar := false) -> void:
	var pal: Dictionary = Balanceamento.ler_json(CamadasPersonagem.PALETAS)["cores_casa"]
	var casa: Dictionary = rv.get("casa", {})
	_fundo.color = Color(str(pal.get(casa.get("principal", ""), "4a3a2a"))).darkened(0.35)
	_borda.border_color = Color(str(pal.get(casa.get("secundaria", ""), "b08a3a")))
	var brasao: Dictionary = rv.get("brasao", {})
	_brasao.texture = GeradorBrasao.textura(brasao, Vector2i(48, 60)) if not brasao.is_empty() else null
	var tex := arte(str(rv.get("retrato", rv.get("id", ""))), expressao)
	_sprite.texture = tex
	_sprite.flip_h = espelhar
	_brasao.visible = tex == null
	_cabeca.visible = tex == null
	_cabeca.flip_h = espelhar
	if tex == null:
		_cabeca.vestir_com.call_deferred(AparenciaRival.pecas(rv), AparenciaRival.casa(rv))  # as camadas só se montam dentro da árvore

## Textura do retrato ({id}_{expressao}, senão {id}_neutro), ou null se ainda
## não há arte.
static func arte(id: String, expressao: String) -> Texture2D:
	for e in [expressao, "neutro"]:
		var caminho := PASTA % [id, e]
		if id != "" and ResourceLoader.exists(caminho):
			return load(caminho)
	return null

## Tem arte própria (não a cabeça montada com as peças)?
func tem_arte() -> bool:
	return _sprite.texture != null
