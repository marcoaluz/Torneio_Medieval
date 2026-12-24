class_name TelaLiga
extends PanelContainer
## Salão da liga (Pacote 3.17, GDD PvP, ligas e temporadas). Abas:
##   Liga: liga, divisão e pontos; procurar adversário (mostra o cavaleiro
##     dele antes da justa) e justar; últimas partidas.
##   Defesa: a configuração de defesa (equipamento, cavalo e habilidades
##     salvos) e o histórico de defesas.
##   Ranking: jogadores e ordens. Temporada: tempo e recompensas por liga.
##   Campeonato: chave de fim de semana.
## Com o servidor (`usar_acao`), o adversário, a semente, os pontos, as defesas
## e o ranking são dele: a tela pede, espera e mostra. Sem ele, tudo é simulado
## pelo serviço Jogador (a tela avisa). Justar pede a ficha do
## adversário a quem hospeda a tela (a vila); sem ninguém ouvindo, vai direto.

## A vila mostra a ficha do adversário e, ao lutar, chama Fluxo.justar_pvp.
signal pedir_justa

var aba := "liga"
var ranking := "jogadores"
var _jog: ServicoJogador
## Esperando a resposta do servidor (os botões de ação ficam presos).
var _esperando := false
## Rankings baixados do servidor: {jogadores: [...], ordens: [...]}.
var _rankings := {}

## Cor da liga (quadro do posto) pelas mesmas molduras das raridades.
const QUADRO_LIGA := {"bronze": "comum", "prata": "comum", "ouro": "lendario", "platina": "incomum", "diamante": "raro", "campeao": "epico"}

@onready var _cab: CabecalhoTela = $Coluna/Cabecalho
@onready var _info: HBoxContainer = $Coluna/Info
@onready var _abas: HBoxContainer = $Coluna/Abas
@onready var _lista: VBoxContainer = $Coluna/Rolagem/Lista
@onready var _mensagem: Label = $Coluna/Mensagem

func _ready() -> void:
	_jog = get_node("/root/Jogador")
	visible = false
	_cab.fechar.connect(func(): visible = false)
	_jog.mudou.connect(func(_s): if visible: montar())

func abrir(qual := "liga") -> void:
	aba = qual
	visible = true
	_mensagem.text = ""
	_rankings.clear()
	if _servidor():
		montar()
		var antes := _defesas_vistas()
		var s := await _pedir("abrir_liga")
		if s["ok"]:
			var novas := 0
			for x: Dictionary in _jog.estado["liga"]["defesas"]:
				novas += 1 if int(x["quando"]) > antes and not x.get("simulado", false) else 0
			_novidades(s.get("temporada_fechada", {}), novas, s.get("abandonada", false))
		return
	var r := _jog.atualizar_liga()
	_novidades(r["temporada_fechada"], int(r["defesas_novas"]))

## O que mudou enquanto o jogador esteve fora.
func _novidades(fechada: Dictionary, defesas_novas: int, abandonada := false) -> void:
	var msgs: Array[String] = []
	if abandonada:
		msgs.append(tr("ERRO_PARTIDA_ABANDONADA"))
	if not fechada.is_empty():
		var f := fechada
		msgs.append(tr("LIGA_TEMPORADA_FECHOU").format({"n": f["temporada"], "liga": tr("LIGA_" + str(f["liga"]).to_upper()), "bau": tr("BAU_" + str(f["bau"]).to_upper())}))
	if defesas_novas > 0:
		msgs.append(tr("LIGA_DEFESAS_NOVAS").format({"n": defesas_novas}))
	_mensagem.text = "  ".join(msgs)
	montar()

## A Nuvem, se o servidor é o dono da liga (senão null: tudo simulado aqui).
func _servidor() -> ServicoNuvem:
	var n := get_node_or_null("/root/Nuvem") as ServicoNuvem
	return n if n and n.usa_acao() else null

## Pede algo ao servidor com os botões presos; erro vira mensagem na tela.
func _pedir(tipo: String) -> Dictionary:
	if _esperando:
		return {"ok": false, "erro": ""}
	_esperando = true
	montar()
	var r := await _servidor().chamar(tipo, [])
	_esperando = false
	if not is_inside_tree():
		return r
	_mensagem.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	montar()
	return r

## Horário da defesa mais nova que o jogador já viu (as seguintes são novidade).
func _defesas_vistas() -> int:
	var d: Array = _jog.estado["liga"]["defesas"]
	return int(d[0]["quando"]) if not d.is_empty() else 0

func _procurar() -> void:
	if _servidor():
		await _pedir("procurar_adversario")
	else:
		_jog.procurar_adversario()
		montar()

## Aviso de que o adversário não é um jogador de verdade ("" se é).
func _origem(simulado: bool) -> String:
	if _servidor():
		return tr("LIGA_CAVALEIRO_DO_REINO") if simulado else ""
	return tr("LIGA_SIMULADO")

func montar() -> void:
	_cab.titulo = tr("LIGA_TITULO")
	_mensagem.visible = _mensagem.text != ""
	_montar_posto()
	var lista := []
	for a: String in ["liga", "defesa", "ranking", "temporada", "campeonato"]:
		lista.append([a, tr("LIGA_ABA_" + a.to_upper())])
	Ui.abas(_abas, lista, aba, func(a): aba = a; montar())
	Ui.limpar(_lista)
	match aba:
		"liga": _montar_liga()
		"defesa": _montar_defesa()
		"ranking": _montar_ranking()
		"temporada": _montar_temporada()
		"campeonato": _montar_campeonato()

## Posto do jogador: emblema da liga, divisão, barra até a próxima e poder.
func _montar_posto() -> void:
	Ui.limpar(_info)
	var pos := _jog.liga_atual()
	_info.add_child(Ui.quadro(ArteUi.textura("icone_taca"), QUADRO_LIGA.get(pos["nome"], "comum"), 56))
	var v := Ui.coluna(2)
	_info.add_child(v)
	v.add_child(Ui.rotulo("%s %s" % [tr("LIGA_" + str(pos["nome"]).to_upper()), pos["divisao"]], "Destaque", false))
	var falta := int(pos["para_subir"])
	var por_div := int(_jog.cfg_ligas()["pontos_por_divisao"])
	v.add_child(Ui.barra(por_div - falta if falta >= 0 else 1, por_div if falta >= 0 else 1,
		tr("LIGA_PONTOS").format({"n": pos["pontos"]}) + ("" if falta < 0 else "  " + tr("LIGA_PARA_SUBIR").format({"n": falta}))))
	_info.add_child(Ui.chip("lancas", tr("LIGA_SEU_PODER").format({"n": _jog.poder_jogador()})))

func _montar_liga() -> void:
	var a := _jog.adversario()
	if a.is_empty():
		var c := Ui.cartao()
		_lista.add_child(c)
		var l := Ui.linha(14)
		c.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_lancas"), "vazio", 84))
		l.add_child(Ui.rotulo(tr("LIGA_PROCURAR_DICA")))
		l.add_child(_acao(tr("LIGA_PROCURAR"), "BotaoVerde", "lancas", _procurar))
	else:
		var c := Ui.cartao("Destaque")
		_lista.add_child(c)
		var l := Ui.linha(14)
		c.add_child(l)
		var real: bool = not a.get("simulado", true)
		l.add_child(Ui.quadro(ArteUi.textura("icone_lancas"), "raro" if real else str(a["raridade"]), 84))
		var meio := Ui.coluna(4)
		l.add_child(meio)
		meio.add_child(Ui.rotulo((str(a["nome"]) + "  " + _origem(not real)).strip_edges(), "Destaque"))
		var ch := HFlowContainer.new()
		ch.mouse_filter = Control.MOUSE_FILTER_PASS
		ch.add_child(Ui.chip("lancas", tr("LIGA_PODER").format({"n": a["poder"]}), "Erro" if int(a["poder"]) > _jog.poder_jogador() else "Certo"))
		ch.add_child(Ui.chip("taca", tr("LIGA_PONTOS").format({"n": a["pontos"]})))
		meio.add_child(ch)
		var hab: Array = a["lado"]["habilidades"].map(func(h): return tr("HABILIDADE_" + str(h).to_upper()))
		if real:
			meio.add_child(Ui.rotulo(", ".join(hab), "Suave"))
		else:
			meio.add_child(Ui.rotulo(tr("LIGA_ADVERSARIO_EQUIP").format({"raridade": tr("RARIDADE_" + str(a["raridade"]).to_upper()), "nivel": a["nivel_pecas"],
				"habilidades": ", ".join(hab)}), "Suave"))
		var bts := Ui.coluna(6, false)
		l.add_child(bts)
		bts.add_child(_acao(tr("LIGA_JUSTAR"), "BotaoVerde", "lancas", _justar))
		bts.add_child(_acao(tr("LIGA_OUTRO"), "", "", _procurar))
		if _servidor() and not a.get("campeonato", false):
			meio.add_child(Ui.rotulo(tr("LIGA_OUTRO_AVISO"), "Suave"))
	_lista.add_child(Ui.secao(tr("LIGA_PARTIDAS"), "missoes"))
	var partidas: Array = (_jog.estado["liga"]["partidas"] as Array).slice(0, 6)
	if partidas.is_empty():
		_lista.add_child(Ui.vazio(tr("LIGA_SEM_PARTIDAS")))
	for p: Dictionary in partidas:
		_resultado(tr("LIGA_PARTIDA_VENCEU" if p["venceu"] else "LIGA_PARTIDA_PERDEU").format({"nome": p["adversario"]}), p["venceu"], int(p["pontos"]))

## Linha de resultado: certo ou X, texto e os pontos.
func _resultado(texto: String, bom: bool, pontos: int) -> void:
	var c := Ui.cartao("" if bom else "Apagado")
	_lista.add_child(c)
	var l := Ui.linha()
	c.add_child(l)
	l.add_child(Ui.icone("certo" if bom else "fechar"))
	l.add_child(Ui.rotulo(texto))
	if pontos != 0:
		l.add_child(Ui.chip("taca", "%+d" % pontos, "Certo" if pontos > 0 else "Erro"))

func _montar_defesa() -> void:
	var d := _jog.defesa()
	var c := Ui.cartao("" if d.is_empty() else "Destaque")
	_lista.add_child(c)
	var l := Ui.linha(14)
	c.add_child(l)
	l.add_child(Ui.quadro(ArteUi.textura("icone_ordem"), "raro"))
	var meio := Ui.coluna(6)
	l.add_child(meio)
	if d.is_empty():
		meio.add_child(Ui.rotulo(tr("LIGA_SEM_DEFESA")))
	else:
		meio.add_child(Ui.rotulo(tr("LIGA_DEFESA_PRONTA"), "Destaque"))
		var pecas := HFlowContainer.new()
		pecas.mouse_filter = Control.MOUSE_FILTER_PASS
		meio.add_child(pecas)
		for esp: String in d["equipamento"]:
			var it := _jog.item(d["equipamento"][esp])
			if not it.is_empty():
				var m: Dictionary = Balanceamento.ler("itens")["modelos"].get(it["modelo"], {})
				pecas.add_child(Ui.quadro(ArteUi.icone_item(it["modelo"]), str(m.get("raridade", "comum")), 52))
		var habs: Array = (d["habilidades"] as Array).map(func(h): return tr("HABILIDADE_" + str(h).to_upper()))
		if not habs.is_empty():
			meio.add_child(Ui.rotulo(", ".join(habs), "Suave"))
	_lista.add_child(_acao(tr("LIGA_SALVAR_DEFESA"), "BotaoVerde", "", func(): _jog.salvar_defesa(); _mensagem.text = tr("LIGA_DEFESA_SALVA"); montar()))
	_lista.add_child(Ui.secao((tr("LIGA_HISTORICO_DEFESAS") + "  " + ("" if _servidor() else tr("LIGA_SIMULADO"))).strip_edges(), "missoes"))
	if (_jog.estado["liga"]["defesas"] as Array).is_empty():
		_lista.add_child(Ui.vazio(tr("LIGA_SEM_DEFESAS")))
	for x: Dictionary in _jog.estado["liga"]["defesas"]:
		_resultado(tr("LIGA_DEFENDEU" if x["defendeu"] else "LIGA_NAO_DEFENDEU").format({"nome": x["atacante"]}), x["defendeu"], int(x["pontos"]))

func _montar_ranking() -> void:
	var linha := Ui.linha()
	_lista.add_child(linha)
	for r: String in ["jogadores", "ordens"]:
		var b := Ui.botao(tr("LIGA_RANKING_" + r.to_upper()), "BotaoOuro" if r == ranking else "", "", func(): ranking = r; montar())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		linha.add_child(b)
	var linhas: Array
	if _servidor():
		if not _rankings.has(ranking):
			_lista.add_child(Ui.vazio(tr("LIGA_CARREGANDO")))
			_baixar_ranking(ranking)
			return
		linhas = _rankings[ranking]
		_lista.add_child(Ui.rotulo(tr("LIGA_RANKING_ORDENS_DICA" if ranking == "ordens" else "LIGA_RANKING_DICA"), "Suave"))
		if linhas.is_empty():
			_lista.add_child(Ui.vazio(tr("LIGA_RANKING_VAZIO")))
	else:
		_lista.add_child(Ui.rotulo(tr("LIGA_SIMULADO"), "Suave"))
		linhas = _jog.ranking_jogadores() if ranking == "jogadores" else _jog.ranking_ordens()
	for x: Dictionary in linhas:
		var voce: bool = x.get("voce", false)
		var c := Ui.cartao("Destaque" if voce else "")
		_lista.add_child(c)
		var l := Ui.linha()
		c.add_child(l)
		var pos := int(x["posicao"])
		if pos >= 1 and pos <= 3:
			l.add_child(Ui.icone(["coroa", "taca", "taca"][pos - 1], 32))
		var n := Ui.rotulo(str(pos) if pos > 0 else "%d+" % linhas.size(), "Destaque" if pos <= 3 or voce else "Suave", false)
		n.custom_minimum_size.x = 44 if pos > 3 or pos < 1 else 12
		l.add_child(n)
		l.add_child(Ui.rotulo(str(x["nome"]), "Destaque" if voce else ""))
		l.add_child(Ui.chip("taca", str(int(x["pontos"]))))

## Baixa um ranking uma vez por abertura da tela.
func _baixar_ranking(qual: String) -> void:
	var lista: Array = []
	var r: Dictionary
	if qual == "jogadores":
		r = await _servidor().ranking_jogadores(int(_jog.cfg_ligas()["ranking_simulado"]))
		lista = r.get("lista", [])
	else:
		r = await _servidor().chamar("ranking_ordens", [])
		for o: Dictionary in r.get("ordens", []):
			lista.append({"posicao": lista.size() + 1, "nome": str(o["nome"]), "pontos": int(o["vitorias"])})
	if not is_inside_tree():
		return
	_rankings[qual] = lista
	_mensagem.text = "" if r["ok"] else tr("ERRO_" + str(r["erro"]).to_upper())
	if visible:
		montar()

func _montar_temporada() -> void:
	var t := _jog.temporada()
	_lista.add_child(Ui.secao(tr("LIGA_TEMPORADA").format({"n": t["numero"], "tempo": Vila.formatar_tempo(int(t["restante_s"]))}), "relogio"))
	var minha := str(_jog.liga_atual()["nome"])
	for r: Dictionary in t["recompensas"]:
		var c := Ui.cartao("Destaque" if r["liga"] == minha else "")
		_lista.add_child(c)
		var l := Ui.linha()
		c.add_child(l)
		l.add_child(Ui.quadro(ArteUi.textura("icone_taca"), QUADRO_LIGA.get(r["liga"], "comum"), 48))
		l.add_child(Ui.rotulo(tr("LIGA_" + str(r["liga"]).to_upper()), "Destaque" if r["liga"] == minha else ""))
		if r["liga"] == minha:
			l.add_child(Ui.selo(tr("LIGA_VOCE_AQUI")))
		l.add_child(Ui.chip("bau", tr("BAU_" + str(r["bau"]).to_upper())))
	_lista.add_child(Ui.rotulo(tr("LIGA_REINICIO").format({"pct": int(_jog.cfg_ligas()["reinicio_pct"])}), "Suave"))

func _montar_campeonato() -> void:
	var c := _jog.campeonato()
	_lista.add_child(Ui.secao((tr("LIGA_CAMPEONATO_ABERTO" if c["aberto"] else "LIGA_CAMPEONATO_FECHADO") + "  " + ("" if _servidor() else tr("LIGA_SIMULADO"))).strip_edges(), "coroa"))
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_child(g)
	for i in (c["chave"] as Array).size() / 2:
		var cart := Ui.cartao()
		g.add_child(cart)
		var l := Ui.linha(8)
		cart.add_child(l)
		var a := Ui.rotulo(str(c["chave"][i * 2]))
		a.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.add_child(a)
		l.add_child(Ui.icone("lancas"))
		l.add_child(Ui.rotulo(str(c["chave"][i * 2 + 1])))
	for i in (c["premios"] as Array).size():
		var cart := Ui.cartao("Pronto" if int(c["rodada"]) > i else "")
		_lista.add_child(cart)
		var l := Ui.linha()
		cart.add_child(l)
		l.add_child(Ui.rotulo(tr("LIGA_RODADA").format({"n": i + 1}), "", false))
		var pr := Ui.recompensa(c["premios"][i])
		pr.alignment = FlowContainer.ALIGNMENT_END
		l.add_child(pr)
	if c["eliminado"]:
		_lista.add_child(Ui.vazio(tr("LIGA_ELIMINADO")))
	elif int(c["rodada"]) >= int(c["rodadas"]):
		_lista.add_child(Ui.secao(tr("LIGA_CAMPEAO_DO_FIM_DE_SEMANA"), "coroa"))
	else:
		var b := _acao(tr("LIGA_JOGAR_RODADA").format({"n": int(c["rodada"]) + 1}), "BotaoVerde", "lancas", func():
			var r: Dictionary = await _pedir("jogar_campeonato") if _servidor() else _jog.jogar_campeonato()
			if r["ok"]:
				_justar()
			elif r["erro"] != "":
				_mensagem.text = tr("ERRO_" + str(r["erro"]).to_upper())
				_mensagem.visible = true)
		b.disabled = not c["aberto"] or _esperando
		_lista.add_child(b)

func _acao(texto: String, variacao: String, nome_icone: String, acao: Callable) -> Button:
	var b := Ui.botao(texto, variacao, nome_icone, acao)
	b.custom_minimum_size.x = 180
	b.disabled = _esperando
	return b

## Justar no PvP: a ficha do adversário antes (pela vila); sem vila, direto.
func _justar() -> void:
	if pedir_justa.get_connections().is_empty():
		justar_direto()
	else:
		pedir_justa.emit()

## Abre a arena (com o servidor, ele começa a partida antes; sem rede, avisa).
func justar_direto() -> void:
	var r := await (get_node("/root/Fluxo") as FluxoTelas).justar_pvp()
	if not r["ok"] and is_inside_tree():
		_mensagem.text = tr("ERRO_" + str(r["erro"]).to_upper())
		montar()
