extends SceneTree
## Arte e composição da vila (tools/desenhar_vila.py e desenhar_mapa.py): toda
## folha tem um quadro por estágio e cada estágio é um desenho diferente; as
## medidas batem com a folha; o terreno cobre tudo o que a câmera mostra; na
## abertura (16:9) todo prédio está à vista, fora da ficha, dos botões do topo
## e do botão Justar; nenhum prédio fica em cima do outro.

var _falhas := 0

func _initialize() -> void:
	var vila: Dictionary = Balanceamento.ler("vila")
	var arte: Dictionary = Balanceamento.ler_json(PredioVila.DADOS_ARTE)
	var amb: Dictionary = Balanceamento.ler_json(AmbienteVila.DADOS)
	var quadro := Vector2i(int(arte["quadro"][0]), int(arte["quadro"][1]))
	for nome: String in vila["ordem"]:
		var n := int(vila["predios"][nome]["estagios"])
		var img: Image = (load(PredioVila.PASTA_ARTE + nome + ".png") as Texture2D).get_image()
		var luz: Image = (load(PredioVila.PASTA_ARTE + nome + "_luz.png") as Texture2D).get_image()
		var med: Dictionary = arte["predios"][nome]
		_checa("%s: folha com %d quadros" % [nome, n], img.get_size() == Vector2i(quadro.x * n, quadro.y) and luz.get_size() == img.get_size())
		_checa("%s: medidas de cada estagio" % nome, med["fumaca"].size() == n and med["recorte"].size() == n)
		for e in n:
			var q := img.get_region(Rect2i(e * quadro.x, 0, quadro.x, quadro.y))
			var usado := q.get_used_rect()
			_checa("%s %d: desenho nao encosta no topo nem embaixo" % [nome, e + 1], usado.position.y > 0 and usado.end.y < quadro.y)
			if e > 0:
				var antes := img.get_region(Rect2i((e - 1) * quadro.x, 0, quadro.x, quadro.y))
				_checa("%s %d: estagio novo muda o desenho" % [nome, e + 1], _diferenca(antes, q) > 0.10)
	# Terreno cobre os limites da câmera.
	var a: Array = amb["chao"]["area"]
	var area := Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
	var mapa: Texture2D = load(ChaoVila.MAPA)
	_checa("mapa do tamanho da area", mapa.get_size() == area.size)
	var l: Array = vila["camera"]["limites"]
	var limites := Rect2(float(l[0]), float(l[1]), float(l[2]) - float(l[0]), float(l[3]) - float(l[1]))
	_checa("terreno cobre o que a camera mostra", area.encloses(limites))
	var zoom := float(vila["camera"]["zoom"])
	_checa("limites cabem a tela 21:9", limites.size.x >= 1260.0 / zoom - 30.0 and limites.size.y >= 540.0 / zoom)
	# Composição da abertura.
	var tela := Vector2(960, 540) / zoom
	var vista := Rect2(Vector2(float(vila["camera"]["centro"][0]), float(vila["camera"]["centro"][1])) - tela * 0.5, tela)
	var na_tela := func(r: Rect2) -> Rect2: return Rect2(vista.position + r.position / zoom, r.size / zoom)
	var tapados := {"ficha": na_tela.call(Rect2(8, 6, 340, 84)), "botoes": na_tela.call(Rect2(660, 6, 292, 70)), "justar": na_tela.call(Rect2(714, 448, 236, 82))}
	var ordem: Array = vila["ordem"]
	for nome: String in ordem:
		var p: Dictionary = vila["predios"][nome]
		var pos := Vector2(float(p["posicao"][0]), float(p["posicao"][1]))
		var tam := Vector2(float(p["tamanho"][0]), float(p["tamanho"][1]))
		var corpo := Rect2(pos - tam * 0.5, tam)
		_checa("%s inteiro na abertura" % nome, vista.encloses(corpo.grow_individual(0, 0, 0, 24)))
		for k: String in tapados:
			_checa("%s livre de %s" % [nome, k], not tapados[k].has_point(pos) and not tapados[k].intersects(corpo.grow_individual(-tam.x * 0.25, 0, -tam.x * 0.25, 0)))
		for outro: String in ordem:
			if outro > nome:
				var o: Dictionary = vila["predios"][outro]
				var ot := Vector2(float(o["tamanho"][0]), float(o["tamanho"][1]))
				_checa("%s e %s sem sobrepor o toque" % [nome, outro], not corpo.intersects(Rect2(Vector2(float(o["posicao"][0]), float(o["posicao"][1])) - ot * 0.5, ot)))
	print("ARTE VILA %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

## Fração dos pixels desenhados que mudou (amostra de 1 a cada 9).
func _diferenca(a: Image, b: Image) -> float:
	var mudou := 0
	var total := 0
	for y in range(0, a.get_height(), 3):
		for x in range(0, a.get_width(), 3):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			if p.a > 0.0 or q.a > 0.0:
				total += 1
				if not p.is_equal_approx(q):
					mudou += 1
	return float(mudou) / maxf(total, 1.0)

func _checa(nome: String, ok: bool) -> void:
	if not ok:
		_falhas += 1
		print("  FALHOU " + nome)
