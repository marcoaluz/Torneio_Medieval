class_name FluxoTelas
extends Node
## Troca de telas do jogo (autoload "Fluxo"). Na abertura, decide pelo passo
## do tutorial salvo no Jogador (GDD Início do jogo):
##   0 título -> 1 criação -> 2 brasão -> 3 justa de exibição (automática,
##   vista da arquibancada, arauto explicando) -> 4 primeira justa (jogada,
##   com dicas) -> 5 primeiro baú (peça já equipada) -> 6 vila.
## As telas avisam quando terminam com concluiu(etapa). Pular o tutorial (quem
## reinstalou) vai da criação e do brasão direto para a vila, com a mesma
## recompensa. Também leva vila ⇄ arena com a disputa do PvE.

const TITULO := "res://game/scenes/ui/tela_titulo.tscn"
const CRIACAO := "res://game/scenes/ui/criacao_personagem.tscn"
const BRASAO := "res://game/scenes/ui/editor_brasao.tscn"
const BAU := "res://game/scenes/ui/tela_bau.tscn"
const VILA := "res://game/scenes/village/vila.tscn"
const ARENA := "res://game/scenes/arena/arena.tscn"

## Modo da justa que a arena vai abrir: "livre", "disputa", "pvp", "exibicao", "tutorial".
var modo_justa := "livre"
## Disputa do PvE em andamento: {torneio, indice} ({} = nenhuma).
var disputa := {}
## Partida de PvP que o servidor começou (`iniciar_pvp`; {} = simulada no aparelho).
var partida_pvp := {}
## Resultado da última disputa (para a vila mostrar ao voltar).
var ultimo_resultado := {}
## O jogador escolheu pular o tutorial.
var pulando_tutorial := false

func _jog() -> ServicoJogador:
	return get_node_or_null("/root/Jogador")

func _metrica(evento: String, dados := {}) -> void:
	var m := get_node_or_null("/root/Metricas") as ServicoMetricas
	if m:
		m.registrar(evento, dados)

## Abertura do jogo: retoma do passo salvo.
func iniciar_jogo() -> void:
	var j := _jog()
	if j == null or j.tutorial_concluido():
		ir_para_vila()
		return
	ir_para_passo(j.tutorial_passo())

func ir_para_passo(passo: int) -> void:
	match passo:
		0: _trocar(TITULO)
		1: _trocar(CRIACAO)
		2: _trocar(BRASAO)
		3: _justa("exibicao")
		4: _justa("tutorial")
		5: _trocar(BAU)
		_: ir_para_vila()

## Uma tela terminou a etapa dela; o fluxo decide a próxima.
func concluiu(etapa: String) -> void:
	var j := _jog()
	if j == null or j.tutorial_concluido():
		if etapa in ["exibicao", "primeira_justa", "disputa", "livre", "pvp"]:
			ir_para_vila()
		return
	var proximo := {"titulo": 1, "criacao": 2, "brasao": 3, "exibicao": 4, "primeira_justa": 5, "bau": 6}.get(etapa, -1) as int
	if proximo < 0:
		return
	if etapa == "titulo":
		_metrica("tutorial_inicio", {"pulando": pulando_tutorial})
	if etapa == "brasao" and pulando_tutorial:
		j.recompensa_tutorial()
		proximo = ServicoJogador.TUTORIAL_CONCLUIDO
		_metrica("tutorial_pulado")
	_metrica("tutorial_passo", {"passo": proximo, "etapa": etapa})
	if proximo >= ServicoJogador.TUTORIAL_CONCLUIDO:
		_metrica("tutorial_fim", {"pulado": pulando_tutorial})
	j.definir_passo_tutorial(proximo)
	ir_para_passo(proximo)

## "Já joguei antes": pula a exibição, a primeira justa e o baú.
func pular_tutorial() -> void:
	pulando_tutorial = true
	concluiu("titulo")

## "Apagar progresso" (configurações) e "Novo jogo" (painel de depuração):
## apaga o save local (guardando as configurações), sobrescreve o da nuvem e
## volta para a criação do personagem, seguindo o Início do jogo do GDD.
func novo_jogo() -> void:
	var j := _jog()
	if j == null:
		return
	j.apagar_progresso()
	pulando_tutorial = false
	modo_justa = "livre"
	disputa = {}
	ultimo_resultado = {}
	_metrica("progresso_apagado")
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	if nuvem:
		await nuvem.apagar_save_nuvem()
	j.definir_passo_tutorial(1)
	ir_para_passo(1)

func ir_para_vila() -> void:
	modo_justa = "livre"
	disputa = {}
	_trocar(VILA)

## Justa de uma disputa do PvE. Com o servidor dono da economia, a semente,
## a configuração e os dois lados vêm dele (`iniciar_disputa`; ficam em
## disputa["servidor"]) e a arena manda as entradas para ele conferir. Sem
## conexão a disputa não começa. {ok, erro}.
func justar(torneio: String, indice: int) -> Dictionary:
	var d := {"torneio": torneio, "indice": indice}
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	if nuvem and nuvem.usa_acao():
		var r := await nuvem.chamar("iniciar_disputa", [torneio, indice])
		if not r.get("ok", false):
			return {"ok": false, "erro": r.get("erro", "sem_conexao")}
		d["servidor"] = r
	disputa = d
	ultimo_resultado = {}
	_justa("disputa")
	return {"ok": true, "erro": ""}

## Revanche heroica contra um campeão já vencido (uma por dia): como justar,
## com o servidor sorteando a semente (`iniciar_revanche`). {ok, erro}.
func justar_revanche(campeao: String) -> Dictionary:
	var d := {"revanche": campeao, "torneio": "", "indice": -1}
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	if nuvem and nuvem.usa_acao():
		var r := await nuvem.chamar("iniciar_revanche", [campeao])
		if not r.get("ok", false):
			return {"ok": false, "erro": r.get("erro", "sem_conexao")}
		d["servidor"] = r
	else:
		var p := _jog().pode_revanche(campeao)
		if not p["ok"]:
			return p
	disputa = d
	ultimo_resultado = {}
	_justa("disputa")
	return {"ok": true, "erro": ""}

## Justa de PvP contra o adversário escolhido no salão da liga (3.17). Com o
## servidor, ele congela os dois lados e a semente (`iniciar_pvp`) e confere no
## fim; sem conexão a justa não começa. {ok, erro}.
func justar_pvp() -> Dictionary:
	var p := {}
	var nuvem := get_node_or_null("/root/Nuvem") as ServicoNuvem
	if nuvem and nuvem.usa_acao():
		p = await nuvem.chamar("iniciar_pvp", [])
		if not p.get("ok", false):
			return {"ok": false, "erro": p.get("erro", "sem_conexao")}
		if p.get("abandonada", false):
			return {"ok": false, "erro": "partida_abandonada"}
	partida_pvp = p
	disputa = {}
	ultimo_resultado = {}
	_justa("pvp")
	return {"ok": true, "erro": ""}

## Justa livre (treino, sem PvE).
func justa_livre() -> void:
	disputa = {}
	_justa("livre")

func em_disputa() -> bool:
	return modo_justa == "disputa" and not disputa.is_empty()

func _justa(modo: String) -> void:
	modo_justa = modo
	_trocar(ARENA)

func _trocar(cena: String) -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file.call_deferred(cena)
