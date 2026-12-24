extends SceneTree
## Telas sociais com jogadores de verdade (ServicoSocial), headless, contra um
## servidor falso em memória: criar ordem, espelho para a vila, membros, pedir
## ajuda e receber, ajudar, doar, torneio, chat, amigo por código, perfil,
## bloquear, denunciar, sair, e nada simulado na tela.

const PASTA := "user://teste_social_servidor/"
const EU := "11111111-1111-4111-8111-111111111111"
const ANA := "22222222-2222-4222-8222-222222222222"

var _falhas := 0
var _srv: ServicoJogador
var _revisao := 0
var _acoes: Array = []
var _rest: Array = []
var _ordem := {}
var _membros: Array = []
var _pedidos: Array = []
var _ajudas: Array = []
var _doacoes: Array = []
var _chat: Array = []
var _amigos: Array = []
var _bloqueios: Array = []
var _denuncias: Array = []

func _initialize() -> void:
	TranslationServer.set_locale("pt_BR")
	await process_frame
	DirAccess.make_dir_recursive_absolute(PASTA)
	var jog: ServicoJogador = root.get_node("Jogador")
	jog.caminho_save = PASTA + "jogador.json"
	jog.estado = jog.novo_estado()
	jog.estado["cavaleiro"]["nome"] = "Isolda"
	jog.estado["cavaleiro"]["nivel"] = 10
	jog.estado["inventario"]["ouro"] = 1000
	jog.estado["inventario"]["materiais"]["sucata"] = 50
	_srv = ServicoJogador.new()
	_srv.caminho_save = PASTA + "servidor.json"
	root.add_child(_srv)
	_srv.estado = jog.estado.duplicate(true)
	var nuvem: ServicoNuvem = root.get_node("Nuvem")
	nuvem._cfg = {"url": "https://falso.supabase.co", "chave_publica": "pub_123", "tentativas": 1, "usar_acao": true}
	nuvem.caminho_sessao = PASTA + "sessao.json"
	nuvem.caminho_fila = PASTA + "acoes.json"
	nuvem.fila = []
	nuvem.sessao = {}
	nuvem.transporte = _falso
	await nuvem.entrar()
	var soc := nuvem.social

	var tela: TelaSocial = load("res://game/scenes/ui/tela_social.tscn").instantiate()
	root.add_child(tela)
	await process_frame
	await tela.abrir("ordem")
	_checa("sem ordem: lista as de verdade", not jog.tem_ordem() and _tem(tela, "Ordem do Leão") and not _tem(tela, tr("SOCIAL_SIMULADO")))

	# Criar: o servidor cobra, a ordem aparece na tela e na vila
	var r: Dictionary = await soc.criar_ordem("Ordem da Rosa")
	_checa("criar ordem", r["ok"] and jog.tem_ordem() and jog.cargo_na_ordem() == "lider" and jog.ouro() == 700)
	_checa("a ordem simulada do save nao e usada", (jog.estado["social"]["ordem"] as Dictionary).is_empty())
	_checa("brasao da ordem para a vila", not jog.brasao_da_ordem().is_empty())
	_membros.append({"ordem_id": _ordem["id"], "jogador_id": ANA, "cargo": "membro"})
	await soc.atualizar("ordem")
	_checa("membro de verdade na lista", _tem(tela, "Ana") and jog.cavaleiros_da_ordem().size() == 1)
	r = await soc.agir_sobre_membro(ANA, "promover")
	_checa("promover", r["ok"] and jog.ordem()["membros"].any(func(m): return m["id"] == ANA and m["cargo"] == "oficial"))

	# Ajuda: pedir, receber de outro (o timer encurta), ajudar o pedido dela
	jog.estado["timers"].append({"id": "t9", "tipo": "treino_cavaleiro", "alvo": "forca", "termina_em": ServicoTempo.agora() + 7200})
	_srv.estado = jog.estado.duplicate(true)
	r = await soc.pedir_ajuda("t9")
	_checa("pedir ajuda", r["ok"] and int(soc.pedido_do_timer("t9").get("aplicadas", -1)) == 0)
	_pedidos[0]["ajudas"] = 1
	var fim0 := int(jog.estado["timers"].back()["termina_em"])
	_checa("ajuda recebida", await soc.atualizar_ajudas() == 1 and int(jog.estado["timers"].back()["termina_em"]) < fim0)
	_pedidos.append({"id": "p-ana", "jogador_id": ANA, "timer_id": "t1", "tipo": "forja", "ajudas": 0, "ajudas_max": 4})
	await soc.atualizar("ordem")
	_checa("pedido dela aparece, o meu nao", soc.pedidos_da_ordem().size() == 1 and soc.pedidos_da_ordem()[0]["nome"] == "Ana")
	r = await soc.ajudar("p-ana")
	_checa("ajudar", r["ok"] and int(r["moeda"]) == 2 and soc.pedidos_da_ordem()[0]["ajudado"] and jog.moeda_ordem() == 2)

	# Doar e torneio
	var d: Dictionary = soc.pedidos_de_doacao()[0]
	r = await soc.doar(d["id"])
	_checa("doar", r["ok"] and d["material"] == "sucata" and jog.material("sucata") == 50 - int(d["quantidade"]))
	_checa("limite de doacao de hoje", soc.doacao_restante_hoje() == int(jog.cfg_ordem()["doacao"]["limite_dia_unidades"]) - int(d["quantidade"]))
	var t := soc.torneio_semana()
	_checa("torneio de verdade", int(t["posicao"]) == 2 and t["ordens"].any(func(o): return o["voce"]) and int(t["minhas_vitorias"]) == 3)
	_checa("premio pendente chama atencao na vila", jog.social_alerta())

	# Chat
	_chat.append({"id": 1, "canal": "global:pt", "de_id": ANA, "de_nome": "Ana", "texto": "Salve!", "chave": ""})
	tela.canal = "global"
	await tela.abrir("chat")
	_checa("chat global", _tem(tela, "Ana: Salve!"))
	r = await soc.chat_enviar("global", "Boa justa", "")
	_checa("mensagem enviada volta como minha", r["ok"] and soc.chat_mensagens("global").back()["de_id"] == "voce")
	_chat.append({"id": 9, "canal": "global:pt", "de_id": ANA, "de_nome": "Ana", "texto": "Outra", "chave": ""})
	_checa("chat atualiza sozinho", await soc.chat_atualizar("global") == 1)
	r = await soc.denunciar(ANA, "Ana", "spam", "Salve!", "global")
	_checa("denuncia gravada", r["ok"] and _denuncias.size() == 1 and _denuncias[0]["canal"] == "global:pt")

	# Amigos, perfil e bloqueio
	r = await soc.adicionar_amigo_por_codigo("TM-ANAANA")
	_checa("amigo por codigo", r["ok"] and soc.amigos().size() == 1 and soc.e_amigo(ANA))
	tela.perfil_id = ANA
	tela.aba = "perfil"
	tela.montar()
	_checa("perfil do outro jogador", _tem(tela, "Ana") and _tem(tela, "TM-ANAANA"))
	r = await soc.bloquear(ANA)
	_checa("bloquear tira dos amigos e do chat", r["ok"] and soc.amigos().is_empty() and soc.bloqueados() == [ANA]
		and not soc.chat_mensagens("global").any(func(m): return m["de_id"] == ANA))
	r = await soc.desbloquear(ANA)
	_checa("desbloquear", r["ok"] and soc.bloqueados().is_empty())

	# Erro do servidor vira mensagem; sair limpa a vila
	r = await soc.criar_ordem("Outra")
	_checa("erro do servidor chega", not r["ok"] and r["erro"] == "ja_tem_ordem")
	r = await soc.sair_ordem()
	_checa("sair da ordem", r["ok"] and not jog.tem_ordem() and jog.brasao_da_ordem().is_empty())
	_checa("nenhuma acao simulada no save", (jog.estado["social"]["amigos"] as Array).is_empty() and (jog.estado["social"]["chat"]["global"] as Array).is_empty())

	tela.queue_free()
	for arq in ["jogador.json", "jogador.json.bak", "servidor.json", "servidor.json.bak", "sessao.json", "acoes.json"]:
		DirAccess.remove_absolute(PASTA + arq)
	print("SOCIAL_SERVIDOR %s" % ("TUDO OK" if _falhas == 0 else "%d FALHA(S)" % _falhas))
	quit(0 if _falhas == 0 else 1)

func _tem(n: Node, texto: String) -> bool:
	if n is Label and texto in (n as Label).text:
		return true
	return n.get_children().any(func(f): return not f.is_queued_for_deletion() and _tem(f, texto))

func _checa(nome: String, ok: bool) -> void:
	print("SOCIAL_SERVIDOR %s %s" % [nome, "OK" if ok else "FALHOU"])
	if not ok:
		_falhas += 1

# ------------------------------------------------------------ servidor falso

func _publico(id: String) -> Dictionary:
	return {"jogador_id": id, "codigo": "TM-ANAANA" if id == ANA else "TM-EUEUEU", "nome": "Ana" if id == ANA else "Isolda", "casa": "Casa Real",
		"nivel": 9, "poder": 60, "pontos": 120, "liga": "bronze", "melhor_liga": "bronze", "titulo": "", "brasao": {},
		"aparencia": {"principal": "verde_floresta", "secundaria": "prata", "corpo": "feminino", "pelagem": "branco"}}

func _falso(metodo: int, url: String, _cab: PackedStringArray, corpo: String) -> Dictionary:
	await process_frame
	var resto := url.trim_prefix("https://falso.supabase.co")
	var caminho := resto.get_slice("?", 0)
	if caminho == "/auth/v1/signup":
		return {"codigo": 200, "corpo": JSON.stringify({"access_token": "t1", "refresh_token": "r1", "expires_in": 3600, "user": {"id": EU, "is_anonymous": true}})}
	if caminho == "/functions/v1/acao":
		var a: Dictionary = ServicoJogador._inteiros(JSON.parse_string(corpo))
		_acoes.append(a["tipo"])
		var r := _aplicar(a["tipo"], a["args"])
		if r["ok"]:
			_revisao += 1
			r.merge({"estado": _srv.estado, "revisao": _revisao}, true)
		return {"codigo": 200, "corpo": JSON.stringify(r)}
	var tabela := caminho.trim_prefix("/rest/v1/")
	_rest.append(tabela)
	if metodo == HTTPClient.METHOD_POST:
		(_bloqueios if tabela == "bloqueio" else _denuncias).append(JSON.parse_string(corpo))
		return {"codigo": 201, "corpo": ""}
	if metodo == HTTPClient.METHOD_DELETE:
		_bloqueios.clear()
		return {"codigo": 204, "corpo": ""}
	var linhas: Array = []
	match tabela:
		"ordem_membro": linhas = _membros.filter(func(m): return "jogador_id=eq." not in resto or m["jogador_id"] == EU)
		"ordem": linhas = [] if _ordem.is_empty() else [_ordem]
		"jogador_publico": linhas = [EU, ANA].filter(func(id): return id in resto).map(_publico)
		"ordem_pedido_ajuda": linhas = _pedidos
		"ordem_ajuda": linhas = _ajudas
		"ordem_doacao": linhas = _doacoes
		"ordem_torneio": linhas = [{"vitorias": 3}]
		"chat_mensagem":
			linhas = _chat.filter(func(m): return str(m["canal"]).uri_encode() in resto)
			linhas.reverse()
		"amigo": linhas = _amigos
		"bloqueio": linhas = _bloqueios
	return {"codigo": 200, "corpo": JSON.stringify(linhas)}

func _aplicar(tipo: String, args: Array) -> Dictionary:
	var ok := {"ok": true, "erro": ""}
	match tipo:
		"ordens_para_entrar":
			ok["ordens"] = [{"id": "o9", "nome": "Ordem do Leão", "brasao": {}, "membros": 4, "poder": 50}]
		"criar_ordem":
			if not _ordem.is_empty():
				return {"ok": false, "erro": "ja_tem_ordem"}
			_srv.estado["inventario"]["ouro"] = int(_srv.estado["inventario"]["ouro"]) - 300
			_ordem = {"id": "o1", "nome": args[0], "brasao": args[1], "criada_em": ""}
			_membros = [{"ordem_id": "o1", "jogador_id": EU, "cargo": "lider"}]
		"sair_ordem":
			_ordem = {}
			_membros = []
		"agir_sobre_membro":
			_membros[1]["cargo"] = "oficial"
		"pedir_ajuda":
			_pedidos.append({"id": "p-eu", "jogador_id": EU, "timer_id": args[0], "tipo": "treino_cavaleiro", "ajudas": 0, "ajudas_max": 4})
		"sincronizar":
			_srv.estado["timers"].back()["termina_em"] = int(_srv.estado["timers"].back()["termina_em"]) - 300
		"ajudar_pedido":
			_ajudas.append({"pedido_id": args[0]})
			_srv.estado["social"]["moeda"] = int(_srv.estado["social"]["moeda"]) + 2
			ok["moeda"] = 2
		"doar":
			_doacoes.append({"quantidade": args[2]})
			_srv._gastar_materiais({args[1]: args[2]})
			ok["moeda"] = 1
		"torneio_semana":
			ok.merge({"semana": _srv.semana_atual(), "ordem_id": "o1", "pontos": 5, "posicao": 2, "premio": {"moeda": 40, "bau": "ferro"},
				"pendente": {"posicao": 1, "moeda": 60, "bau": "ouro"},
				"ordens": [{"ordem_id": "o9", "nome": "Ordem do Leão", "vitorias": 8}, {"ordem_id": "o1", "nome": "Ordem da Rosa", "vitorias": 5}]})
		"chat_enviar":
			_chat.append({"id": _chat.size() + 1, "canal": "global:pt", "de_id": EU, "de_nome": "Isolda", "texto": args[1], "chave": args[2]})
		"adicionar_amigo_por_codigo":
			_amigos.append({"amigo_id": ANA})
			ok["nome"] = "Ana"
		"remover_amigo":
			_amigos.clear()
		_:
			return {"ok": false, "erro": "comando_inexistente"}
	return ok
