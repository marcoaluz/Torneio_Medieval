class_name AparenciaRival
extends RefCounted
## Aparência de um rival (PvE e PvP) nas três telas em que ele aparece: a
## arena, a ficha e o duelo. As peças são as do equipamento dele; corpo, pele,
## cabelo e cavalo saem de um sorteio fixo pelo id, então o mesmo rival é
## sempre igual. Só visual: dados em game/data/personagem/rivais.json.
## `rv` é o rival como rival_para_justa / preparar_pvp / preparar_revanche.

const DADOS := "res://game/data/personagem/rivais.json"

static func pecas(rv: Dictionary) -> Dictionary:
	var cfg: Dictionary = Balanceamento.ler_json(DADOS)
	var id := str(rv.get("id", ""))
	var semente := absi(hash(id))
	var r := {"corpo": "masculino", "rosto": "1", "cabelo": _um(cfg["cabelos"], semente / 7), "pelagem": _um(cfg["pelagens"], semente)}
	if (cfg["femininos"] as Array).any(func(p): return id.begins_with(p)) or (rv.get("pvp", false) and semente % 3 == 0):
		r["corpo"] = "feminino"
	var modelos: Dictionary = Balanceamento.ler("itens")["modelos"]
	var lista: Array = Balanceamento.ler("pve")["rivais"].get(id, {}).get("equipamento", [])
	for m: String in lista:
		r[str(modelos[m]["espaco"])] = str(modelos[m]["visual"])
	if lista.is_empty():
		for faixa: Array in cfg["pvp_por_poder"]:
			if int(rv.get("poder", 0)) >= int(faixa[0]):
				for espaco in ["elmo", "peitoral", "escudo", "lanca"]:
					r[espaco] = str(faixa[1])
				break
	r["caparacao"] = str(cfg["caparacao_por_peitoral"].get(r.get("peitoral", ""), "nenhuma"))
	r.merge(cfg["por_id"].get(id, {}), true)
	return r

static func casa(rv: Dictionary) -> Dictionary:
	var cfg: Dictionary = Balanceamento.ler_json(DADOS)
	var semente := absi(hash(str(rv.get("id", ""))))
	var c: Dictionary = (rv.get("casa", {}) as Dictionary).duplicate()
	c["pele"] = _um(cfg["peles"], semente / 3)
	c["cabelo"] = _um(cfg["cores_cabelo"], semente / 5)
	return c

## Para o cavaleiro montado da arena.
static func vestir_cavaleiro(cav: Cavaleiro, rv: Dictionary) -> void:
	cav.definir_casa(casa(rv))
	cav.camadas().vestir(pecas(rv))
	cav.definir_brasao(rv.get("brasao", {}))

static func _um(lista: Array, n: int) -> String:
	return str(lista[n % lista.size()])
