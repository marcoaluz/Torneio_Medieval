class_name ArteUi
## Peças da interface geradas no PixelLab (tools/gerar_ui.py): textura e caixa
## esticável (9-slice) a partir de game/art/ui/<nome>.png e das bordas de
## game/art/ui/ui.json. Sem o arquivo, devolve null e quem chama mantém o
## desenho antigo.

const PASTA := "res://game/art/ui/"

static func textura(nome: String) -> Texture2D:
	var arq := PASTA + nome + ".png"
	return load(arq) if ResourceLoader.exists(arq) else null

## Caixa esticável: bordas do ui.json (ou `borda`), conteúdo com `margem` px.
## `esticar`: o meio estica (trilho, faixa uniforme) em vez de repetir.
static func caixa(nome: String, margem := Vector2(10, 6), borda := -1, espelhar := false, esticar := false) -> StyleBoxTexture:
	var tex := textura(nome + ("_espelhada" if espelhar else ""))
	if tex == null:
		return null
	var info: Dictionary = Balanceamento.ler_json(PASTA + "ui.json").get(nome, {})
	var b := float(borda if borda >= 0 else int(info.get("borda", 8)))
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = b
	s.texture_margin_right = b
	s.texture_margin_top = b
	s.texture_margin_bottom = b
	s.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH if esticar else StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	s.content_margin_left = margem.x
	s.content_margin_right = margem.x
	s.content_margin_top = margem.y
	s.content_margin_bottom = margem.y
	return s

## Material que pinta o ícone de uma peça com as cores da casa do jogador (a
## mesma paleta do corpo, pela máscara <ícone>_mascara.png); null sem máscara.
static func material_da_casa(tex: Texture2D) -> ShaderMaterial:
	var arq := tex.resource_path.trim_suffix(".png") + "_mascara.png"
	if not tex.resource_path.begins_with(PASTA_ICONES) or not ResourceLoader.exists(arq):
		return null
	var jog := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Jogador") as ServicoJogador
	var mat := ShaderMaterial.new()
	mat.shader = CamadasPersonagem.SHADER
	mat.set_shader_parameter("cores", PackedColorArray(CamadasPersonagem.cores_da_casa(AparenciaJogador.casa(jog) if jog and jog.tem_personagem() else {})))
	mat.set_shader_parameter("usa_mascara", true)
	mat.set_shader_parameter("mascara", load(arq))
	return mat

const PASTA_ICONES := "res://game/art/sprites/icones/"

## Ícone da peça pelo modelo do item (tools/gerar_icones_itens.py); null sem arte.
static func icone_item(modelo: String) -> Texture2D:
	var m: Dictionary = Balanceamento.ler("itens")["modelos"].get(modelo, {})
	if m.is_empty():
		return null
	var arq := "res://game/art/sprites/icones/%s_%s.png" % [m["espaco"], m["visual"]]
	if not ResourceLoader.exists(arq) and m.has("visual_provisorio"):
		arq = "res://game/art/sprites/icones/%s_%s.png" % [m["espaco"], m["visual_provisorio"]]  # arte própria ainda não feita
	return load(arq) if ResourceLoader.exists(arq) else null

