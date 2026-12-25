// Guarda do jogador, intenção e finta do rival, e firmar na sela (2026-12-25).
// Regra nova em GDScript e TypeScript; aqui, as propriedades do lado do
// servidor (a paridade com o GDScript vem das gravações em tests/shared/).

import { describe, test } from "node:test";
import assert from "node:assert/strict";
import { Justa } from "../../functions/_shared/regra/justa.ts";
import { Fase } from "../../functions/_shared/regra/justa_fases.ts";
import * as Impacto from "../../functions/_shared/regra/impacto.ts";
import * as Mira from "../../functions/_shared/regra/mira.ts";
import { IaRival, centro_da_zona } from "../../functions/_shared/regra/ia_rival.ts";
import { refazer_justa, validar_entradas } from "../../functions/_shared/servidor/disputa.ts";
import { carregar_dados } from "./comum.ts";
import type { Dados } from "./comum.ts";

function cfg(): Dados {
  const c: Dados = {};
  for (const n of ["justa", "galope", "mira", "impacto"]) c[n] = carregar_dados(`balance/${n}.json`);
  return c;
}
const padrao = carregar_dados("balance/padrao.json");
const lado = (): Dados => ({ cavaleiro: { ...padrao["cavaleiro"] }, cavalo: { ...padrao["cavalo"] } });
const perfis = carregar_dados("balance/ia_rival.json")["perfis"];

type Entrada = [number, string, number, number];

/**
 * Joga uma justa com o rival da IA. O jogador larga 100 ms depois da bandeira, toca no compasso,
 * ergue o escudo na Corrida se `guarda` (sempre) ou se a lança do rival mostra o capacete
 * ("le"), solta a lança logo no começo da Mira no peito e se firma `firmar_antes` ms antes do
 * choque (-1 = não firma). Devolve as entradas e os eventos.
 */
function jogar(semente: number, perfil: Dados, opc: { guarda?: "sempre" | "le" | "nunca"; firmar_antes?: number } = {}) {
  const c = cfg();
  const j = new Justa(c, lado(), lado(), semente, perfil);
  const entradas: Entrada[] = [];
  const eventos: Dados[] = [...j.iniciar()];
  const peito = { x: 80, y: -860 };
  let segurou = false;
  while (!j.terminou()) {
    const f = j.fases.fase;
    const t = j.fases.tempo_total_ms;
    if (f === Fase.LARGADA && !j.tocou_largada && j.fases.tempo_na_fase_ms === j.bandeira_ms + 100) {
      entradas.push([t, "tocar", 0, 0]);
      eventos.push(...j.tocar());
    } else if (f === Fase.CORRIDA) {
      const g = opc.guarda ?? "nunca";
      const quer = g === "sempre" || (g === "le" && j.intencao_rival === "capacete");
      if (quer !== (j.guarda_jogador === "alta")) {
        const ev = j.definir_guarda(quer);
        if (ev.length > 0) entradas.push([t, "guarda", quer ? 1 : 0, 0]);
        eventos.push(...ev);
      }
      if (j.jogador.t_ms > 0 && j.jogador.t_ms % j.jogador.compasso_ms() === 0) {
        entradas.push([t, "tocar", 0, 0]);
        eventos.push(...j.tocar());
      }
      segurou = false;
    } else if (f === Fase.MIRA) {
      if (!segurou) {
        j.mirar(peito);
        entradas.push([t, "mirar", peito.x, peito.y]);
        entradas.push([t, "soltar", 0, 0]);
        eventos.push(...j.soltar());
        segurou = true;
      }
      const antes = j.fases.duracao_ms(Fase.MIRA) - j.fases.tempo_na_fase_ms;
      if ((opc.firmar_antes ?? -1) >= 0 && antes === opc.firmar_antes && j.firmou === "") {
        entradas.push([t, "firmar", 0, 0]);
        eventos.push(...j.firmar());
      }
    }
    eventos.push(...j.avancar(1));
  }
  return { entradas, eventos, justa: j, cfg: c };
}

describe("firmar na sela", () => {
  test("qualidade pelo tempo até o choque", () => {
    const c = cfg()["impacto"];
    const f = c["firmar"];
    assert.equal(Impacto.qualidade_firmar(c, 0), "perfeita");
    assert.equal(Impacto.qualidade_firmar(c, f["perfeita_ms"]), "perfeita");
    assert.equal(Impacto.qualidade_firmar(c, f["perfeita_ms"] + 1), "boa");
    assert.equal(Impacto.qualidade_firmar(c, f["janela_ms"]), "boa");
    assert.equal(Impacto.qualidade_firmar(c, f["janela_ms"] + 1), "cedo");
    assert.equal(Impacto.reducao_firmar(c, "cedo"), 0);
    assert.equal(Impacto.reducao_firmar(c, ""), 0);
    assert.ok(Impacto.reducao_firmar(c, "perfeita") > Impacto.reducao_firmar(c, "boa"));
    assert.equal(Impacto.qualidade_firmar({}, 0), "cedo");
  });

  test("firmar tira da chance de cair de quem leva o golpe", () => {
    const c = cfg()["impacto"];
    const golpeador = (extra: Dados): Dados => ({
      cavaleiro: { forca: 50, precisao: 50, equilibrio: 50 }, zona: "capacete",
      velocidade: 100, velocidade_nominal: 100, ritmo_milesimos: 750, largada: "boa", ...extra,
    });
    const chance = (firmar: number): number => {
      const r = Impacto.resolver(c, { jogador: golpeador({}), rival: golpeador({ firmar_milesimos: firmar, zona: "erro" }) }, { chance_milesimos: () => false } as never);
      return r["jogador"]["chance_derrubar_milesimos"];
    };
    assert.ok(chance(90) < chance(0), `${chance(90)} < ${chance(0)}`);
    assert.ok(chance(180) <= chance(90));
    assert.equal(chance(-50), chance(0), "valor negativo não aumenta a chance");
  });

  test("só depois de soltar, só na Mira, uma vez por passada", () => {
    const c = cfg();
    const j = new Justa(c, lado(), lado(), 7, perfis["novato"]);
    j.iniciar();
    assert.deepEqual(j.firmar(), [], "fora da Mira não firma");
    while (j.fases.fase !== Fase.MIRA) j.avancar(1);
    assert.deepEqual(j.firmar(), [], "segurando a lança ainda não firma");
    j.mirar({ x: 80, y: -860 });
    j.soltar();
    const ev = j.firmar();
    assert.equal(ev.length, 1);
    assert.equal(ev[0]["tipo"], "firmou");
    assert.equal(ev[0]["qualidade"], "cedo", "no começo da Mira é cedo demais");
    assert.deepEqual(j.firmar(), [], "a segunda tentativa não conta");
  });

  test("firmar perfeito reduz a chance do golpe do rival na mesma justa", () => {
    let comparou = 0;
    for (let s = 1; s <= 40; s++) {
      const sem = jogar(s, perfis["agressivo"]);
      const com = jogar(s, perfis["agressivo"], { firmar_antes: 60 });
      const i_sem = sem.eventos.find((e) => e["tipo"] === "impacto");
      const i_com = com.eventos.find((e) => e["tipo"] === "impacto");
      const f = com.eventos.find((e) => e["tipo"] === "firmou");
      assert.equal(f?.["qualidade"], "perfeita");
      // Firmar não sorteia nada: a 1ª passada é a mesma até o choque.
      assert.equal(i_com["rival"]["zona_final"], i_sem["rival"]["zona_final"]);
      assert.ok(i_com["rival"]["chance_derrubar_milesimos"] <= i_sem["rival"]["chance_derrubar_milesimos"]);
      if (i_sem["rival"]["chance_derrubar_milesimos"] > 0) {
        assert.ok(i_com["rival"]["chance_derrubar_milesimos"] < i_sem["rival"]["chance_derrubar_milesimos"]);
        comparou += 1;
      }
    }
    assert.ok(comparou > 5, `golpes do rival com chance de derrubar: ${comparou}`);
  });
});

describe("guarda do jogador", () => {
  test("escudo alto cobre o capacete e abre o peito na zona do golpe", () => {
    const m = cfg()["mira"];
    const capacete = centro_da_zona(m, "capacete");
    assert.equal(Mira.zona_no_ponto(m, capacete, 50, 0), "capacete");
    assert.equal(Mira.zona_no_ponto(m, capacete, 50, 0, "alta"), "escudo");
  });

  test("só na Corrida; o evento sai uma vez por troca", () => {
    const c = cfg();
    const j = new Justa(c, lado(), lado(), 3, perfis["equilibrado"]);
    j.iniciar();
    assert.deepEqual(j.definir_guarda(true), [], "fora da Corrida não muda");
    while (j.fases.fase !== Fase.CORRIDA) j.avancar(1);
    assert.equal(j.definir_guarda(true)[0]["guarda"], "alta");
    assert.deepEqual(j.definir_guarda(true), [], "já está alta");
    assert.equal(j.definir_guarda(false)[0]["guarda"], "");
    j.definir_guarda(true);
    while (j.fases.fase !== Fase.MIRA) j.avancar(1);
    assert.deepEqual(j.definir_guarda(false), [], "na Mira a guarda está travada");
    assert.equal(j.guarda_jogador, "alta");
  });

  test("ler a lança do rival e erguer o escudo tira golpes no capacete", () => {
    let capacete_nunca = 0;
    let capacete_le = 0;
    for (let s = 1; s <= 60; s++) {
      for (const e of jogar(100 + s, perfis["agressivo"]).eventos) {
        if (e["tipo"] === "impacto" && e["rival"]["zona_final"] === "capacete") capacete_nunca += 1;
      }
      for (const e of jogar(100 + s, perfis["agressivo"], { guarda: "le" }).eventos) {
        if (e["tipo"] === "impacto" && e["rival"]["zona_final"] === "capacete") capacete_le += 1;
      }
    }
    assert.ok(capacete_le < capacete_nunca, `capacete: lendo ${capacete_le}, sem escudo ${capacete_nunca}`);
  });
});

describe("intenção e finta do rival", () => {
  test("escudo alto na passada anterior puxa a mira para o peito", () => {
    const p = { ...perfis["agressivo"], mira_variar_milesimos: 0, mira_le_guarda_milesimos: 1000 };
    const ia = new IaRival(p, 1);
    assert.equal(ia.escolher_intencao(""), "capacete");
    assert.equal(ia.escolher_intencao("alta"), "peito");
  });

  test("finta volta para a zona preferida; sem a chave não sorteia", () => {
    const ia = new IaRival({ ...perfis["equilibrado"], finta_milesimos: 1000 }, 1);
    assert.equal(ia.fintar("capacete"), "peito", "mostrou o capacete e bate no peito, o preferido");
    assert.equal(ia.fintar("peito"), "peito", "mostrando a preferida, nunca troca");
    assert.equal(new IaRival({ ...perfis["equilibrado"], zona_preferida: "escudo" }, 1).escolher_intencao(""), "escudo");
    const sem = { ...perfis["equilibrado"] };
    delete sem["finta_milesimos"];
    assert.equal(new IaRival(sem, 1).fintar("peito"), "peito");
  });

  test("a intenção sai no começo da Corrida, a finta no começo da Mira", () => {
    const { eventos } = jogar(11, { ...perfis["equilibrado"], mira_variar_milesimos: 1000, finta_milesimos: 1000 });
    const intencao = eventos.find((e) => e["tipo"] === "intencao_rival");
    const finta = eventos.find((e) => e["tipo"] === "finta_rival");
    assert.ok(intencao && finta);
    assert.notEqual(finta["zona"], intencao["zona"]);
  });
});

describe("servidor refaz as entradas novas", () => {
  test("guarda e firmar são entradas válidas e a justa refeita é igual", () => {
    const r = jogar(21, perfis["equilibrado"], { guarda: "le", firmar_antes: 100 });
    assert.ok(r.entradas.some((e) => e[1] === "guarda") || r.entradas.some((e) => e[1] === "firmar"));
    assert.equal(validar_entradas(r.entradas, {}), "");
    const d = { cfg: r.cfg, lado_jogador: lado(), lado_rival: lado(), semente: 21, perfil_rival: perfis["equilibrado"] };
    const refeita = refazer_justa(d, r.entradas);
    const impactos = (ev: Dados[]) => JSON.stringify(ev.filter((e) => ["impacto", "firmou", "guarda_jogador", "fim"].includes(e["tipo"])));
    assert.equal(impactos(refeita.eventos), impactos(r.eventos));
  });
});
