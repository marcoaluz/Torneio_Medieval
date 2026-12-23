class_name TelaHabilidades
extends PanelContainer
## Habilidades especiais e conjuntos (Pacote 3.16, GDD Habilidades especiais
## e Conjuntos), aberta pelo campo de treino. Mostra os espaços (o segundo
## abre por nível ou liga), as habilidades conhecidas com grupo, ciclo e
## efeito (tirados de impacto.json), e o progresso de cada conjunto (2 peças
## dão bônus; completo libera a habilidade). Usar uma habilidade troca a do
## mesmo grupo. Tudo pelo serviço Jogador.

var _jog: ServicoJogador

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _info: Label = $Coluna/Info
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _erro: Label = $Coluna/Erro

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(func(): visible = false)
	_jog.mudou.connect(func(_s): if visible: montar())

func abrir() -> void:
	_erro.text = ""
	visible = true
	montar()

func montar() -> void:
	_cab.titulo = tr("HABS_TITULO")
	_erro.visible = _erro.text != ""
	Ui.limpar(_lista)
	var cfg: Dictionary = Balanceamento.ler("progressao")["habilidades"]
	var em_uso := _jog.habilidades_em_uso()
	_info.text = tr("HABS_ESPACOS").format({"usados": em_uso.size(), "espacos": _jog.espacos_habilidade(),
		"nivel": int(cfg["segundo_espaco_nivel"]), "liga": tr("LIGA_" + str(cfg["segundo_espaco_liga"]).to_upper())})
	var defs: Dictionary = Balanceamento.ler("impacto")["habilidades"]
	for h: String in _jog.habilidades_conhecidas():
		var usando := em_uso.has(h)
		var ofensiva := str(defs[h]["grupo"]) == "ofensiva"
		var c := Ui.cartao("Destaque" if usando else "")
		_lista.add_child(c)
		var l := Ui.linha(12)
		c.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_raio" if ofensiva else "icone_escudo"), "lendario" if ofensiva else "raro"))
		var meio := Ui.coluna(2)
		l.add_child(meio)
		meio.add_child(Ui.rotulo(tr("HABILIDADE_" + h.to_upper()), "Destaque"))
		meio.add_child(Ui.rotulo(tr("HABS_GRUPO_" + str(defs[h]["grupo"]).to_upper()), "Suave"))
		meio.add_child(Ui.rotulo(descricao(h)))
		var b := Ui.botao(tr("HABS_TIRAR") if usando else tr("HABS_USAR"), "" if usando else "BotaoVerde", "", func(): alternar(h))
		b.custom_minimum_size.x = 120
		l.add_child(b)
	_lista.add_child(Ui.secao(tr("HABS_CONJUNTOS"), "projeto"))
	var ef := _jog.efeito_conjuntos()
	var conjs: Dictionary = Balanceamento.ler("itens")["conjuntos"]
	for c: String in conjs:
		if c.begins_with("_"):
			continue
		var n := int(ef["contagem"].get(c, 0))
		var total := int(ef["total"].get(c, 0))
		var bonus: Array[String] = []
		for k: String in conjs[c].get("bonus_2", {}):
			bonus.append("+%d %s" % [int(conjs[c]["bonus_2"][k]), tr("ATRIBUTO_" + k.to_upper())])
		var hab := str(conjs[c].get("habilidade", ""))
		var cart := Ui.cartao("Destaque" if total > 0 and n >= total else ("" if n > 0 else "Apagado"))
		_lista.add_child(cart)
		var l := Ui.linha(12)
		cart.add_child(l)
		var esq := Ui.coluna(4)
		esq.size_flags_stretch_ratio = 0.8
		l.add_child(esq)
		esq.add_child(Ui.rotulo(tr("CONJUNTO_" + c.to_upper()), "Destaque" if n > 0 else "Suave"))
		esq.add_child(Ui.barra(n, total, "%d/%d" % [n, total], "BarraVerde" if n >= total else ""))
		var dir := Ui.coluna(2)
		l.add_child(dir)
		dir.add_child(Ui.rotulo(tr("HABS_BONUS_2").format({"bonus": ", ".join(bonus)}), "Certo" if n >= 2 else "Suave"))
		if hab != "":
			dir.add_child(Ui.rotulo(tr("HABS_BONUS_COMPLETO").format({"habilidade": tr("HABILIDADE_" + hab.to_upper())}), "Certo" if n >= total else "Suave"))

## Efeito em texto, tirado dos dados (ciclo, derrubada, dano, bloqueio).
func descricao(h: String) -> String:
	var d: Dictionary = Balanceamento.ler("impacto")["habilidades"][h]
	var vence := str(d["vence"])
	var partes: Array[String] = [tr("HABS_FAMILIA").format({"vence": tr("HABILIDADE_" + vence.to_upper())}) if vence != "" else tr("HABS_SEM_CICLO")]
	if int(d["derrubada_bonus_milesimos"]) > 0:
		partes.append(tr("HABS_EFEITO_DERRUBADA").format({"v": int(d["derrubada_bonus_milesimos"]) / 10}))
	if int(d["dano_bonus_pct"]) > 0:
		partes.append(tr("HABS_EFEITO_DANO").format({"v": int(d["dano_bonus_pct"])}))
	if int(d["bloqueio_milesimos"]) > 0:
		partes.append(tr("HABS_EFEITO_BLOQUEIO").format({"v": int(d["bloqueio_milesimos"]) / 10}))
	if int(d.get("derrubada_reducao_milesimos", 0)) > 0:
		partes.append(tr("HABS_EFEITO_FIRMEZA").format({"v": int(d["derrubada_reducao_milesimos"]) / 10}))
	if int(d.get("precisao_bonus_pct", 0)) > 0:
		partes.append(tr("HABS_EFEITO_PRECISAO").format({"v": int(d["precisao_bonus_pct"])}))
	if int(d.get("exposicao_milesimos", 0)) > 0:
		partes.append(tr("HABS_EFEITO_EXPOSICAO").format({"v": int(d["exposicao_milesimos"]) / 10}))
	return " · ".join(partes)

## Usa ou tira: usar troca a do mesmo grupo; sem espaço, sai a mais antiga.
func alternar(h: String) -> void:
	var defs: Dictionary = Balanceamento.ler("impacto")["habilidades"]
	var lista := _jog.habilidades_em_uso()
	if lista.has(h):
		lista.erase(h)
	else:
		lista = lista.filter(func(x): return defs[x]["grupo"] != defs[h]["grupo"])
		lista.append(h)
		while lista.size() > _jog.espacos_habilidade():
			lista.pop_front()
	var r := _jog.equipar_habilidades(lista)
	_erro.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	montar()
