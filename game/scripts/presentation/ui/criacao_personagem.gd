class_name CriacaoPersonagem
extends Control
## Tela de criação de personagem (Pacote 2.2, GDD Início do jogo): corpo,
## rosto, cabelo e cor, tom de pele, nome e nome da casa, cores da casa e
## pelagem do cavalo inicial, com pré-visualização ao vivo do cavaleiro
## montado e do retrato. Opções em game/data/personagem/opcoes_criacao.json,
## nomes para sortear em game/data/texto/nomes_sorteio.json. Confirmar pede
## ao serviço Jogador (que valida o nome com o filtro de ofensivos).

signal personagem_criado

const OPCOES := "res://game/data/personagem/opcoes_criacao.json"
const SORTEIO := "res://game/data/texto/nomes_sorteio.json"

## Escolhas atuais (mesmas chaves de Jogador.criar_personagem).
var escolha := {}

var _op: Dictionary
var _pal: Dictionary
var _seletores := {}
var _amostras := {}
## Aba do formulário: "cavaleiro" ou "casa".
var aba := "cavaleiro"
var _grupos := {}  ## aba -> coluna com os campos dela
var _rng := RandomNumberGenerator.new()

@onready var _campos: VBoxContainer = $Quadro/Coluna/Corpo/Formulario/Rolagem/Campos
@onready var _nome: LineEdit
@onready var _casa: LineEdit
@onready var _cab: CabecalhoTela = $Quadro/Coluna/Cabecalho
@onready var _abas: HBoxContainer = $Quadro/Coluna/Corpo/Formulario/Abas
@onready var _erro: Label = $Quadro/Coluna/Corpo/Formulario/Erro
@onready var _cavaleiro: Cavaleiro = $Quadro/Coluna/Corpo/Nicho/Previa/Cavaleiro
@onready var _retrato: CamadasPersonagem = $Quadro/Coluna/Corpo/Nicho/Previa/Retrato

func _ready() -> void:
	_op = _ler(OPCOES)
	_pal = _ler(CamadasPersonagem.PALETAS)
	_cab.titulo = tr("CRIACAO_TITULO")
	_cab.botao_fechar.visible = false
	$Quadro/Coluna/Corpo/Formulario/Botoes/Sortear.text = tr("CRIACAO_SORTEAR")
	$Quadro/Coluna/Corpo/Formulario/Botoes/Confirmar.text = tr("CRIACAO_CONFIRMAR")
	$Quadro/Coluna/Corpo/Formulario/Botoes/Sortear.pressed.connect(sortear)
	$Quadro/Coluna/Corpo/Formulario/Botoes/Confirmar.pressed.connect(confirmar)
	_mostrar_erro("")
	escolha = {"nome": "", "nome_casa": "", "corpo": _op["corpos"][0], "rosto": _op["rostos"][0],
		"cabelo": _op["cabelos"][0], "cor_cabelo": "castanho", "pele": "media",
		"cor_principal": "azul_real", "cor_secundaria": "ouro_velho", "pelagem": _op["pelagens"][0]}
	_montar()
	_cavaleiro.animar("galope", 0.6)
	_retrato.tocar("respirar")
	atualizar_previa()

## Preenche os campos com escolhas aleatórias (nome conforme o corpo).
func sortear() -> void:
	var nomes := _ler(SORTEIO)
	for chave: String in _seletores:
		var lista: Array = _op[_plural(chave)]
		(_seletores[chave] as Seletor).escolher(lista[_rng.randi() % lista.size()])
	for chave: String in ["cor_cabelo", "pele"]:
		var lista: Array = _op[_lista_cor(chave)]
		(_amostras[chave] as AmostrasCor).escolher(lista[_rng.randi() % lista.size()])
	# Cores da casa pela regra das tinturas (um metal e uma cor: sempre combinam).
	var par := GeradorBrasao.sortear_cores(_rng, _op["cores_casa"])
	(_amostras["cor_principal"] as AmostrasCor).escolher(par[0])
	(_amostras["cor_secundaria"] as AmostrasCor).escolher(par[1])
	var lista_nomes: Array = nomes["femininos"] if escolha["corpo"] == "feminino" else nomes["masculinos"]
	_nome.text = lista_nomes[_rng.randi() % lista_nomes.size()]
	_casa.text = nomes["casas"][_rng.randi() % nomes["casas"].size()]
	_mostrar_erro("")

func confirmar() -> void:
	escolha["nome"] = _nome.text
	escolha["nome_casa"] = _casa.text
	var jog := get_node_or_null("/root/Jogador") as ServicoJogador
	if jog == null:
		return
	var r := jog.criar_personagem(escolha)
	if not r["ok"]:
		_mostrar_erro(tr("ERRO_" + str(r["erro"]).to_upper()))
		if _nome.text.strip_edges() == "":
			_mudar_aba("cavaleiro")
		elif _casa.text.strip_edges() == "":
			_mudar_aba("casa")
		return
	_mostrar_erro("")
	personagem_criado.emit()
	var f := get_node_or_null("/root/Fluxo") as FluxoTelas
	if f and not jog.tutorial_concluido():
		f.concluiu("criacao")

func atualizar_previa() -> void:
	var casa := {"principal": escolha["cor_principal"], "secundaria": escolha["cor_secundaria"],
		"pele": escolha["pele"], "cabelo": escolha["cor_cabelo"]}
	_cavaleiro.definir_casa(casa)
	_cavaleiro.camadas().vestir({"corpo": escolha["corpo"], "pelagem": escolha["pelagem"]})
	# O brasão só é escolhido no passo seguinte: até lá, a estrela nas cores da casa.
	var brasao := GeradorBrasao.completar({"cor1": casa["principal"], "cor2": casa["secundaria"], "cor_simbolo": casa["secundaria"]})
	_cavaleiro.definir_brasao(brasao)
	_retrato.definir_casa(casa)
	_retrato.vestir({"corpo": escolha["corpo"], "rosto": escolha["rosto"], "cabelo": escolha["cabelo"]})
	_retrato.definir_brasao(brasao)

func _mostrar_erro(texto: String) -> void:
	_erro.text = texto
	_erro.visible = texto != ""

func _montar() -> void:
	for id in ["cavaleiro", "casa"]:
		_grupos[id] = Ui.coluna(6)
		_grupos[id].size_flags_vertical = Control.SIZE_FILL
		_campos.add_child(_grupos[id])
	_nome = _campo_texto("cavaleiro", "CRIACAO_NOME")
	_campo_seletor("cavaleiro", "corpo", "CRIACAO_CORPO", "CORPO_")
	if (_op["rostos"] as Array).size() > 1:  # com um rosto só não há o que escolher
		_campo_seletor("cavaleiro", "rosto", "CRIACAO_ROSTO", "")
	_campo_seletor("cavaleiro", "cabelo", "CRIACAO_CABELO", "")
	_campo_cor("cavaleiro", "cor_cabelo", "CRIACAO_COR_CABELO", "cabelos", "CABELO_")
	_campo_cor("cavaleiro", "pele", "CRIACAO_PELE", "peles", "PELE_")
	_casa = _campo_texto("casa", "CRIACAO_CASA")
	_campo_cor("casa", "cor_principal", "CRIACAO_COR_PRINCIPAL", "cores_casa", "COR_")
	_campo_cor("casa", "cor_secundaria", "CRIACAO_COR_SECUNDARIA", "cores_casa", "COR_")
	_campo_seletor("casa", "pelagem", "CRIACAO_PELAGEM", "PELAGEM_")
	_mudar_aba(aba)

func _mudar_aba(id: String) -> void:
	aba = id
	Ui.abas(_abas, _grupos.keys().map(func(a): return [a, tr("CRIACAO_ABA_" + str(a).to_upper())]), aba, _mudar_aba)
	for g: String in _grupos:
		_grupos[g].visible = g == aba

## Linha "nome: campo" dentro do grupo da aba.
func _linha(grupo: String, chave_texto: String, campo: Control) -> void:
	var l := Ui.linha(8)
	var r := Ui.rotulo(tr(chave_texto), "Destaque")
	r.size_flags_horizontal = Control.SIZE_FILL
	r.custom_minimum_size.x = 110
	r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_child(r)
	campo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_child(campo)
	_grupos[grupo].add_child(l)

func _campo_texto(grupo: String, chave_texto: String) -> LineEdit:
	var e := LineEdit.new()
	e.max_length = 20
	e.placeholder_text = tr(chave_texto)
	e.custom_minimum_size.y = 64
	_linha(grupo, chave_texto, e)
	return e

func _campo_seletor(grupo: String, chave: String, chave_texto: String, prefixo: String) -> void:
	var s := Seletor.new()
	var lista: Array = []
	for v: String in _op[_plural(chave)]:
		var texto := tr(prefixo + v.to_upper()) if prefixo != "" else tr("CRIACAO_OPCAO").format({"n": v})
		lista.append({"valor": v, "texto": texto})
	s.definir_opcoes(lista, escolha[chave])
	s.mudou.connect(func(v): escolha[chave] = v; atualizar_previa())
	_linha(grupo, chave_texto, s)
	_seletores[chave] = s

func _campo_cor(grupo: String, chave: String, chave_texto: String, grupo_paleta: String, prefixo: String) -> void:
	var a := AmostrasCor.new()
	a.columns = 4
	var cores := {}
	for nome: String in _op[_lista_cor(chave)]:
		cores[nome] = Color(_pal[grupo_paleta][nome])
	a.definir(cores, escolha[chave], prefixo)
	_linha(grupo, chave_texto, a)
	a.escolhida.connect(func(n): escolha[chave] = n; atualizar_previa())
	_amostras[chave] = a

static func _plural(chave: String) -> String:
	return {"corpo": "corpos", "rosto": "rostos", "cabelo": "cabelos", "pelagem": "pelagens"}[chave]

static func _lista_cor(chave: String) -> String:
	return {"cor_cabelo": "cores_cabelo", "pele": "peles", "cor_principal": "cores_casa", "cor_secundaria": "cores_casa"}[chave]

static func _ler(caminho: String) -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(caminho))
	return v if v is Dictionary else {}
