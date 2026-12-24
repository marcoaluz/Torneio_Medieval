class_name ServicoSocial
extends Node
## Funções sociais com jogadores de verdade (3.8 no cliente): ordem, ajuda,
## doações, torneio, chat, amigos, bloqueio e denúncia. Filho da Nuvem, usado
## só com o servidor ligado (`usar_acao`); sem ele as telas falam direto com o
## ServicoJogador, que simula tudo.
##
## Mesmos nomes de função do ServicoJogador, para a TelaSocial trocar de fonte
## sem mudar. As leituras (`amigos()`, `pedidos_da_ordem()`...) devolvem o que
## já foi baixado, na hora; `atualizar(aba)` baixa pela REST (a RLS decide o
## que o jogador vê) e avisa `mudou`. As ações são da Edge Function `acao`
## (corrotinas: esperar com await) e baixam de novo o que mudaram.
## A ordem baixada fica espelhada em `Jogador.ordem_remota`, para a vila e o
## perfil continuarem usando `tem_ordem()`, `ordem()` e `brasao_da_ordem()`.

signal mudou

const PUBLICO := "jogador_publico?select=jogador_id,codigo,nome,casa,nivel,poder,pontos,liga,melhor_liga,aparencia,brasao,titulo"

## Esperando o servidor numa ação (a tela mostra e não manda outra).
var ocupado := false

var _nuvem: ServicoNuvem
var _jog: ServicoJogador
var _ordens: Array = []
var _pedidos: Array = []
var _doado_hoje := 0
var _doados: Array = []  ## ids de doação já feitos nesta sessão
var _torneio := {}
var _chat := {"ordem": [], "global": []}
var _amigos: Array = []
var _bloqueados: Array = []
var _publicos := {}  ## jogador_id -> linha de jogador_publico

func _init(nuvem: ServicoNuvem = null, jog: ServicoJogador = null) -> void:
	name = "Social"
	_nuvem = nuvem
	_jog = jog

func _eu() -> String:
	return str(_nuvem.sessao.get("usuario", ""))

## Id de tela: o próprio jogador é sempre "voce".
func _id(jogador_id: Variant) -> String:
	return "voce" if str(jogador_id) == _eu() else str(jogador_id)

# --------------------------------------------------------------- leituras (REST)

## Baixa o que uma aba mostra ("ordem", "chat", "amigos", "perfil").
func atualizar(aba: String) -> void:
	match aba:
		"ordem":
			await atualizar_ordem()
			if _jog.tem_ordem():
				await _baixar_pedidos()
				await _baixar_doacoes()
				await _baixar_torneio()
			else:
				var r := await _nuvem.chamar("ordens_para_entrar", [_jog._idioma_chat()])
				_ordens = r.get("ordens", [])
		"chat":
			await _baixar_bloqueados()
			for canal in ["ordem", "global"]:
				await _baixar_chat(canal)
		"amigos":
			await _baixar_amigos()
			await _baixar_bloqueados()
	mudou.emit()

## Ordem do jogador com os membros, espelhada em Jogador.ordem_remota.
func atualizar_ordem() -> void:
	var eu := _eu()
	var meu := await _nuvem.ler_tabela("ordem_membro?select=ordem_id,cargo&jogador_id=eq.%s" % eu)
	if not meu["ok"]:
		return
	if (meu["linhas"] as Array).is_empty():
		_definir_ordem({})
		return
	var oid := str(meu["linhas"][0]["ordem_id"])
	var o := await _nuvem.ler_tabela("ordem?select=id,nome,brasao,criada_em&id=eq.%s" % oid)
	var ms := await _nuvem.ler_tabela("ordem_membro?select=jogador_id,cargo&ordem_id=eq.%s" % oid)
	if not o["ok"] or not ms["ok"] or (o["linhas"] as Array).is_empty():
		return
	await _baixar_publicos((ms["linhas"] as Array).map(func(m): return str(m["jogador_id"])))
	var membros: Array = []
	for m: Dictionary in ms["linhas"]:
		var p: Dictionary = _publicos.get(str(m["jogador_id"]), {})
		membros.append({"id": _id(m["jogador_id"]), "nome": str(p.get("nome", "")), "cargo": str(m["cargo"]), "poder": int(p.get("poder", 0)),
			"pontos": int(p.get("pontos", 0)), "simulado": false, "aparencia": p.get("aparencia", {})})
	_definir_ordem({"id": oid, "nome": str(o["linhas"][0]["nome"]), "brasao": o["linhas"][0]["brasao"], "cargo": str(meu["linhas"][0]["cargo"]),
		"simulada": false, "membros": membros})

func _definir_ordem(o: Dictionary) -> void:
	if _jog.ordem_remota != o:
		_jog.ordem_remota = o
		_jog.mudou.emit("social")

func _baixar_publicos(ids: Array) -> void:
	if ids.is_empty():
		return
	var r := await _nuvem.ler_tabela(PUBLICO + "&jogador_id=in.(%s)" % ",".join(PackedStringArray(ids)))
	for p: Dictionary in r.get("linhas", []):
		_publicos[str(p["jogador_id"])] = p

func _baixar_pedidos() -> void:
	var agora := Time.get_datetime_string_from_unix_time(ServicoTempo.agora()) + "Z"
	var r := await _nuvem.ler_tabela("ordem_pedido_ajuda?select=id,jogador_id,timer_id,tipo,ajudas,ajudas_max&expira_em=gt.%s&order=criado_em.desc&limit=50" % agora)
	if not r["ok"]:
		return
	var minhas := await _nuvem.ler_tabela("ordem_ajuda?select=pedido_id&ajudante_id=eq.%s&order=em.desc&limit=200" % _eu())
	var ajudei: Array = (minhas.get("linhas", []) as Array).map(func(x): return str(x["pedido_id"]))
	_pedidos = (r["linhas"] as Array).map(func(p): return {"id": str(p["id"]), "membro_id": _id(p["jogador_id"]), "timer": str(p["timer_id"]),
		"nome": str(_publicos.get(str(p["jogador_id"]), {}).get("nome", "")), "tipo": str(p["tipo"]), "ajudas": int(p["ajudas"]),
		"max": int(p["ajudas_max"]), "ajudado": ajudei.has(str(p["id"])) or int(p["ajudas"]) >= int(p["ajudas_max"])})

func _baixar_doacoes() -> void:
	var r := await _nuvem.ler_tabela("ordem_doacao?select=quantidade&de_id=eq.%s&dia=eq.%d" % [_eu(), _jog.dia_atual()])
	if r["ok"]:
		_doado_hoje = (r["linhas"] as Array).reduce(func(t, x): return t + int(x["quantidade"]), 0)

func _baixar_torneio() -> void:
	var r := await _nuvem.chamar("torneio_semana", [])
	if not r.get("ok", false):
		return
	var minhas := await _nuvem.ler_tabela("ordem_torneio?select=vitorias&semana=eq.%d&jogador_id=eq.%s" % [int(r["semana"]), _eu()])
	_torneio = {"semana": int(r["semana"]), "pontos": int(r["pontos"]), "posicao": int(r["posicao"]), "premio": r["premio"],
		"pendente": r.get("pendente", {}), "restante_s": maxi(0, _jog._inicio_da_semana(int(r["semana"]) + 1) - ServicoTempo.agora()),
		"minhas_vitorias": int(minhas["linhas"][0]["vitorias"]) if minhas["ok"] and not (minhas["linhas"] as Array).is_empty() else 0,
		"ordens": (r["ordens"] as Array).map(func(o): return {"nome": str(o["nome"]), "pontos": int(o["vitorias"]), "voce": str(o["ordem_id"]) == str(r["ordem_id"])})}

func _canal(canal: String) -> String:
	return "ordem:" + str(_jog.ordem_remota.get("id", "")) if canal == "ordem" else "global:" + _jog._idioma_chat()

func _baixar_chat(canal: String) -> int:
	if canal == "ordem" and not _jog.tem_ordem():
		_chat["ordem"] = []
		return 0
	var r := await _nuvem.ler_tabela("chat_mensagem?select=id,de_id,de_nome,texto,chave&canal=eq.%s&order=id.desc&limit=%d"
		% [_canal(canal).uri_encode(), int(_jog.cfg_ordem()["chat"]["mensagens_max"])])
	if not r["ok"]:
		return 0
	var antes: Array = _chat[canal]
	var ultimo := int(antes.back()["id"]) if not antes.is_empty() else 0
	var lista: Array = []
	for m: Dictionary in r["linhas"]:
		lista.push_front({"id": int(m["id"]), "de_id": _id(m["de_id"]), "de_nome": str(m["de_nome"]), "texto": str(m["texto"]), "chave": str(m["chave"])})
	_chat[canal] = lista
	return lista.filter(func(m): return int(m["id"]) > ultimo).size()

func _baixar_amigos() -> void:
	var r := await _nuvem.ler_tabela("amigo?select=amigo_id&jogador_id=eq.%s&order=desde.asc" % _eu())
	if not r["ok"]:
		return
	var ids: Array = (r["linhas"] as Array).map(func(x): return str(x["amigo_id"]))
	await _baixar_publicos(ids)
	_amigos = ids.map(func(id): return {"id": id, "nome": str(_publicos.get(id, {}).get("nome", ""))})

func _baixar_bloqueados() -> void:
	var r := await _nuvem.ler_tabela("bloqueio?select=bloqueado_id&jogador_id=eq.%s" % _eu())
	if not r["ok"]:
		return
	_bloqueados = (r["linhas"] as Array).map(func(x): return str(x["bloqueado_id"]))
	await _baixar_publicos(_bloqueados.filter(func(id): return not _publicos.has(id)))

# ---------------------------------------------------- leituras (já baixadas)

func ordens_para_entrar() -> Array:
	return _ordens

func pedidos_da_ordem() -> Array:
	return _pedidos.filter(func(p): return p["membro_id"] != "voce" and not _bloqueados.has(p["membro_id"]))

## Pedido aberto de um timer meu: {aplicadas, atrasos} (atrasos só pelo tamanho: o máximo de ajudas).
func pedido_do_timer(timer_id: String) -> Dictionary:
	for p: Dictionary in _pedidos:
		if p["membro_id"] == "voce" and p["timer"] == timer_id:
			var vagas: Array = []
			vagas.resize(int(p["max"]))
			return {"aplicadas": int(p["ajudas"]), "atrasos": vagas}
	return {}

## Uma sugestão de doação por membro: o material doável de que o jogador tem
## mais, na quantidade menor da faixa. [{id, membro_id, nome, material, quantidade, atendido}].
func pedidos_de_doacao() -> Array:
	var mats: Dictionary = _jog.cfg_ordem()["doacao"]["materiais"]
	var melhor := ""
	for m: String in mats:
		if melhor == "" or _jog.material(m) * int(mats[melhor][0]) > _jog.material(melhor) * int(mats[m][0]):
			melhor = m
	var r: Array = []
	for m: Dictionary in _jog.ordem_remota.get("membros", []):
		if m["id"] != "voce" and not _bloqueados.has(m["id"]):
			r.append({"id": m["id"], "membro_id": m["id"], "nome": m["nome"], "material": melhor, "quantidade": int(mats[melhor][0]),
				"atendido": _doados.has(m["id"])})
	return r

func doacao_restante_hoje() -> int:
	return RegraOrdem.doacao_restante(_doado_hoje, _jog.cfg_ordem())

## {semana, pontos, minhas_vitorias, posicao, ordens, premio, pendente, restante_s}; {} até baixar.
func torneio_semana() -> Dictionary:
	return _torneio

func chat_mensagens(canal: String) -> Array:
	return (_chat[canal] as Array).filter(func(m): return not _bloqueados.has(m["de_id"]))

func amigos() -> Array:
	return _amigos

func bloqueados() -> Array:
	return _bloqueados

func e_amigo(id: String) -> bool:
	return _amigos.any(func(a): return a["id"] == id)

func codigos_de_teste(_quantos := 3) -> Array:
	return []

## Perfil no mesmo formato do ServicoJogador; o que o servidor não publica
## (títulos, recordes, renome) fica de fora e a tela pula. {} se não foi baixado.
func perfil_publico(id := "voce") -> Dictionary:
	if id == "" or id == "voce":
		return _jog.perfil_publico("voce")
	var p: Dictionary = _publicos.get(id, {})
	if p.is_empty():
		return {}
	var a: Dictionary = p.get("aparencia", {})
	var lg := RegraLiga.posicao(int(p["pontos"]), _jog.cfg_ligas())
	var cargo := ""
	for m: Dictionary in _jog.ordem_remota.get("membros", []):
		if m["id"] == id:
			cargo = str(m["cargo"])
	return {"id": id, "simulado": false, "nome": str(p["nome"]), "nivel": int(p["nivel"]), "casa_nome": str(p["casa"]),
		"casa": {"principal": a.get("principal", "azul_real"), "secundaria": a.get("secundaria", "ouro_velho"), "metal": a.get("metal", "ferro"),
			"pele": a.get("pele", "media"), "cabelo": a.get("cabelo", "castanho")},
		"brasao": p.get("brasao", {}), "corpo": a.get("corpo", "masculino"), "rosto": a.get("rosto", "1"), "cabelo": a.get("estilo_cabelo", "1"),
		"pelagem": a.get("pelagem", "alazao"), "liga": {"nome": lg["nome"], "divisao": lg["divisao"], "pontos": int(p["pontos"])},
		"melhor_liga": str(p["melhor_liga"]), "poder": int(p["poder"]), "titulo": str(p["titulo"]),
		"titulos": [str(p["titulo"])] if str(p["titulo"]) != "" else [], "renome": -1, "melhores": {}, "codigo": str(p["codigo"]),
		"ordem_nome": str(_jog.ordem_remota.get("nome", "")) if cargo != "" else "", "cargo": cargo, "amigo": e_amigo(id)}

# --------------------------------------------------------------------- ações

## Ação da Edge Function; dando certo, baixa a aba de novo. Uma por vez.
func _agir(tipo: String, args: Array, aba: String) -> Dictionary:
	if ocupado:
		return {"ok": false, "erro": ""}
	ocupado = true
	mudou.emit()
	var r := await _nuvem.chamar(tipo, args)
	if r.get("ok", false):
		await atualizar(aba)
	ocupado = false
	mudou.emit()
	return r

func criar_ordem(nome: String) -> Dictionary:
	return await _agir("criar_ordem", [nome, _jog._brasao_da_casa(), _jog._idioma_chat()], "ordem")

func entrar_ordem(id: String) -> Dictionary:
	return await _agir("entrar_ordem", [id], "ordem")

func sair_ordem() -> Dictionary:
	return await _agir("sair_ordem", [], "ordem")

func dissolver_ordem() -> Dictionary:
	return await _agir("dissolver_ordem", [], "ordem")

func agir_sobre_membro(id: String, acao: String) -> Dictionary:
	return await _agir("agir_sobre_membro", [id, acao], "ordem")

func passar_lideranca(id: String) -> Dictionary:
	return await _agir("passar_lideranca", [id], "ordem")

func renomear_ordem(nome: String) -> Dictionary:
	return await _agir("editar_ordem", [nome, _jog.brasao_da_ordem()], "ordem")

func editar_brasao_ordem(brasao: Dictionary) -> Dictionary:
	return await _agir("editar_ordem", ["", GeradorBrasao.completar(brasao)], "ordem")

func pedir_ajuda(timer_id: String) -> Dictionary:
	return await _agir("pedir_ajuda", [timer_id], "ordem")

func ajudar(id: String) -> Dictionary:
	return await _agir("ajudar_pedido", [id], "ordem")

func doar(id: String) -> Dictionary:
	for p: Dictionary in pedidos_de_doacao():
		if p["id"] == id:
			var r := await _agir("doar", [id, p["material"], int(p["quantidade"])], "ordem")
			if r.get("ok", false):
				_doados.append(id)
				mudou.emit()
			return r
	return {"ok": false, "erro": "membro_inexistente"}

func resgatar_torneio() -> Dictionary:
	return await _agir("resgatar_torneio", [], "ordem")

func chat_enviar(canal: String, texto := "", rapida := "") -> Dictionary:
	return await _agir("chat_enviar", [canal, texto, rapida, _jog._idioma_chat()], "chat")

func adicionar_amigo_por_codigo(codigo: String) -> Dictionary:
	return await _agir("adicionar_amigo_por_codigo", [codigo], "amigos")

func adicionar_amigo(id: String) -> Dictionary:
	if not _publicos.has(id):
		return {"ok": false, "erro": "membro_inexistente"}
	return await adicionar_amigo_por_codigo(str(_publicos[id]["codigo"]))

func remover_amigo(id: String) -> Dictionary:
	return await _agir("remover_amigo", [id], "amigos")

## Bloqueio e denúncia não são economia: o jogador grava direto, pela RLS.
func bloquear(id: String) -> Dictionary:
	if id == "" or id == "voce":
		return {"ok": false, "erro": "alvo_invalido"}
	var r := await _nuvem.gravar_linha(HTTPClient.METHOD_POST, "bloqueio", {"bloqueado_id": id})
	if r["ok"]:
		if e_amigo(id):
			await remover_amigo(id)
		await _baixar_bloqueados()
	mudou.emit()
	return r

func desbloquear(id: String) -> Dictionary:
	var r := await _nuvem.gravar_linha(HTTPClient.METHOD_DELETE, "bloqueio?jogador_id=eq.%s&bloqueado_id=eq.%s" % [_eu(), id], {})
	if r["ok"]:
		_bloqueados = _bloqueados.filter(func(b): return b != id)
	mudou.emit()
	return r

func denunciar(alvo_id: String, _nome: String, motivo: String, trecho := "", canal := "") -> Dictionary:
	if alvo_id == "" or alvo_id == "voce":
		return {"ok": false, "erro": "alvo_invalido"}
	return await _nuvem.gravar_linha(HTTPClient.METHOD_POST, "denuncia", {"alvo_id": alvo_id, "motivo": motivo,
		"trecho": trecho.substr(0, int(_jog.cfg_ordem()["chat"]["texto_max"])), "canal": _canal(canal) if canal != "" else ""})

# ---------------------------------------------------------- relógio da tela

## Mensagens novas do chat aberto (a tela chama a cada poucos segundos).
func chat_atualizar(canal := "global") -> int:
	if ocupado:
		return 0
	var n := await _baixar_chat(canal)
	if n > 0:
		mudou.emit()
	return n

## Ajudas que chegaram nos meus pedidos: o servidor corta o timer na próxima ação.
func atualizar_ajudas() -> int:
	if ocupado or not _pedidos.any(func(p): return p["membro_id"] == "voce"):
		return 0
	var soma := func(): return _pedidos.reduce(func(t, p): return t + (int(p["ajudas"]) if p["membro_id"] == "voce" else 0), 0)
	var antes: int = soma.call()
	await _baixar_pedidos()
	var novas: int = int(soma.call()) - antes
	if novas > 0:
		await _nuvem.chamar("sincronizar", [])
		mudou.emit()
	return maxi(novas, 0)
