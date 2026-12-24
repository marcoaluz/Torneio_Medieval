class_name ChaoVila
extends Node2D
## Terreno da vila: uma imagem só (game/art/sprites/vila/chao/mapa.png) com a
## grama, as ruas, a praça com a fonte, a muralha, o riacho, as plantações e as
## árvores, desenhada por tools/desenhar_mapa.py a partir das posições dos
## prédios (vila.json) e de ambiente.json > chao. Sem a imagem, `montar`
## devolve false e o chão provisório fica.

const MAPA := "res://game/art/sprites/vila/chao/mapa.png"

func montar(cfg: Dictionary) -> bool:
	if not ResourceLoader.exists(MAPA):
		return false
	var mapa := Sprite2D.new()
	mapa.name = "Mapa"
	mapa.texture = load(MAPA)
	mapa.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mapa.centered = false
	mapa.position = Vector2(float(cfg["area"][0]), float(cfg["area"][1]))
	add_child(mapa)
	return true
