// Ponta a ponta num PostgreSQL de verdade (local, descartável): as migrações, as
// funções SQL, a RLS e o tratamento de ações com dois jogadores reais. Rodar com
// `bash supabase/tests/banco/rodar.sh` (não fala com o Supabase).
// deno-lint-ignore-file no-explicit-any
import { createRequire } from "node:module";
const pg = createRequire(process.env.TM_NODE_MODULES + "/")("pg");
const R = new URL("../../../", import.meta.url).pathname;
const PORTA = Number(process.env.TM_PG_PORTA);
const { tratar_acao } = await import(R + "supabase/functions/_shared/servidor/handler.ts");
const { BancoSupabase } = await import(R + "supabase/functions/_shared/servidor/banco_supabase.ts");
const { bal, PERS } = await import(R + "supabase/tests/regra/fixtura.ts");
const srv = new pg.Pool({ host: "127.0.0.1", port: PORTA, user: "postgres", max: 4 });
srv.on("connect", (c: any) => { c.query("set role service_role"); });
pg.types.setTypeParser(20, (v: string) => Number(v));
const val = (v: unknown) => (v !== null && typeof v === "object" ? JSON.stringify(v) : v);
class Q implements PromiseLike<unknown> {
  cols = "*"; w: string[] = []; p: unknown[] = []; ord = ""; lim = ""; um = false; ins: Record<string, unknown> | null = null; del = false; upd: Record<string, unknown> | null = null; conf = "";
  t: string;
  constructor(t: string) { this.t = t; }
  select(c: string) { this.cols = c; return this; }
  private f(c: string, o: string, v: unknown) { this.p.push(v); this.w.push(`${c} ${o} $${this.p.length}`); return this; }
  eq(c: string, v: unknown) { return this.f(c, "=", v); }
  gt(c: string, v: unknown) { return this.f(c, ">", v); }
  ilike(c: string, v: unknown) { return this.f(c, "ilike", v); }
  in(c: string, v: unknown[]) { this.p.push(v.map(String)); this.w.push(`${c}::text = any($${this.p.length})`); return this; }
  order(c: string, o?: { ascending: boolean }) { this.ord = ` order by ${c}${o?.ascending === false ? " desc" : ""}`; return this; }
  limit(n: number) { this.lim = ` limit ${n}`; return this; }
  maybeSingle() { this.um = true; return this; }
  async run() {
    try {
      const q = `select ${this.cols} from public.${this.t}${this.w.length ? " where " + this.w.join(" and ") : ""}${this.ord}${this.lim}`;
      const r = await srv.query(q, this.p);
      return { data: this.um ? r.rows[0] ?? null : r.rows, error: null };
    } catch (e) { return { data: null, error: { message: (e as Error).message } }; }
  }
  then(a: never, b: never) { return this.run().then(a, b) as never; }
}
const cliente = {
  from: (t: string) => new Q(t),
  async rpc(nome: string, args: Record<string, unknown>) {
    const k = Object.keys(args);
    try {
      const r = await srv.query(`select * from public.${nome}(${k.map((x, i) => `${x} => $${i + 1}`).join(", ")})`, k.map((x) => val(args[x])));
      const c = r.fields;
      const escalar = c.length === 1 && c[0].name === nome;
      return { data: escalar ? (r.rows[0]?.[nome] ?? null) : r.rows, error: null };
    } catch (e) { return { data: null, error: { message: `${nome}: ${(e as Error).message}` } }; }
  },
};
let agora = Math.floor(Date.now() / 1000);
const dep = { banco: new BancoSupabase(cliente as never), bal, agora: () => agora, sorteio: () => 12345 + Math.floor(Math.random() * 1e8),
  verificador: { async confirmar() {} } as never, verificar_anuncio: async () => true };
const adm = new pg.Pool({ host: "127.0.0.1", port: PORTA, user: "postgres" });
async function novo(): Promise<string> { const r = await adm.query("insert into auth.users default values returning id"); return r.rows[0].id; }
async function agir(j: string, tipo: string, ...args: unknown[]) {
  const r = await tratar_acao({ jogador_id: j, id: crypto.randomUUID(), tipo, args }, dep);
  return { ...r.corpo, status: r.status } as Record<string, any>;
}
/** Como o app: papel authenticated com o id do jogador (RLS valendo). */
async function como(j: string, sql: string, p: unknown[] = []) {
  const c = await adm.connect();
  try { await c.query("begin"); await c.query("select set_config('request.jwt.claim.sub', $1, true)", [j]); await c.query("set local role authenticated");
    const r = await c.query(sql, p); await c.query("commit"); return r.rows; }
  catch (e) { await c.query("rollback"); return (e as Error).message; } finally { c.release(); }
}
let falhas = 0;
const ok = (n: string, c: boolean, x: unknown = "") => { if (!c) falhas++; console.log(c ? "ok  " : "FALHOU", n, c ? "" : JSON.stringify(x).slice(0, 400)); };
await adm.query("truncate auth.users cascade");
const A = await novo(), B = await novo();
for (const j of [A, B]) {
  await como(j, "insert into public.jogador (id, nome, casa) values ($1, 'x', 'y')", [j]);
  const r = await agir(j, "criar_personagem", { ...PERS, nome: j === A ? "Isolda" : "Bruno" });
  ok("criar personagem", r.ok, r);
  await adm.query("update public.save_jogador set dados = jsonb_set(jsonb_set(jsonb_set(dados, '{cavaleiro,nivel}', '10'), '{inventario,ouro}', '2000'), '{criado_em}', '1700000000') where jogador_id = $1", [j]);
}
// PvP
let r = await agir(B, "salvar_defesa"); ok("B salva a defesa", r.ok, r);
r = await agir(A, "abrir_liga"); ok("A abre a liga", r.ok, r);
r = await agir(A, "procurar_adversario"); ok("A enfrenta B de verdade", r.ok && r.adversario.nome === "Bruno" && r.adversario.simulado === false, r);
r = await agir(A, "iniciar_pvp"); ok("partida congelada", r.ok && Number.isInteger(r.semente), r);
agora += 60;
r = await agir(A, "concluir_pvp_conferido", []); ok("partida conferida (A parado perde)", r.ok && r.venceu === false, r);
r = await agir(B, "sincronizar"); ok("B recebe os pontos e o aviso", r.ok && r.estado.liga.pontos === bal("economia").ligas.defesa_vencida && r.estado.liga.defesas[0].atacante === "Isolda", r.estado?.liga);
r = await agir(B, "sincronizar"); ok("uma vez so", r.estado.liga.defesas.length === 1);
const rk = await como(A, "select nome, pontos from public.jogador_publico order by pontos desc limit 20"); ok("ranking lido pelo app", Array.isArray(rk) && rk[0].nome === "Bruno" && rk[0].pontos === bal("economia").ligas.defesa_vencida, rk);
// Ordem
r = await agir(A, "criar_ordem", "Ordem da Rosa", { simbolo: "torre" }, "pt"); ok("A cria a ordem", r.ok, r);
r = await agir(B, "ordens_para_entrar", "pt"); ok("B ve a ordem na lista", r.ok && r.ordens.length === 1 && r.ordens[0].membros === 1, r);
r = await agir(B, "entrar_ordem", r.ordens[0].id); ok("B entra", r.ok, r);
const mb = await como(B, "select jogador_id, cargo from public.ordem_membro"); ok("membros visiveis", Array.isArray(mb) && mb.length === 2, mb);
r = await agir(A, "treinar_cavaleiro", "forca"); ok("A treina", r.ok, r);
let timer = r.estado.timers[0]?.id;
r = await agir(A, "pedir_ajuda", timer); ok("A pede ajuda", r.ok, r);
const pd: any = await como(B, "select id, ajudas from public.ordem_pedido_ajuda"); ok("B ve o pedido", Array.isArray(pd) && pd.length === 1, pd);
const fim0 = (await agir(A, "sincronizar")).estado.timers[0].termina_em;
r = await agir(B, "ajudar_pedido", pd[0].id); ok("B ajuda e ganha moeda", r.ok && r.moeda === 2, r);
r = await agir(A, "sincronizar"); ok("o timer de A encurta", (r.estado.timers[0]?.termina_em ?? 0) < fim0, [fim0, r.estado.timers]);
r = await agir(B, "doar", A, "sucata", 3); ok("B doa", r.ok || r.erro === "material_insuficiente", r); console.log("     doacao:", r.ok ? "feita" : r.erro);
r = await agir(B, "torneio_semana"); ok("torneio", r.ok && r.pendente !== undefined, r);
r = await agir(B, "ranking_ordens"); ok("ranking das ordens", r.ok, r);
// Chat, amigos, bloqueio, denuncia
r = await agir(A, "chat_enviar", "ordem", "Salve!", "", "pt"); ok("A fala na ordem", r.ok, r);
r = await agir(A, "chat_enviar", "global", "Boa tarde", "", "pt"); ok("A fala no global", r.ok, r);
ok("B le as duas", ((await como(B, "select * from public.chat_mensagem")) as unknown[]).length === 2);
const C = await novo(); await como(C, "insert into public.jogador (id) values ($1)", [C]);
ok("C so le o global", ((await como(C, "select * from public.chat_mensagem")) as unknown[]).length === 1);
const cod: any = await como(A, "select codigo from public.jogador_publico where nome = 'Bruno'");
r = await agir(A, "adicionar_amigo_por_codigo", cod[0].codigo); ok("amigo por codigo", r.ok && r.nome === "Bruno", r);
ok("bloquear pelo app", Array.isArray(await como(A, "insert into public.bloqueio (bloqueado_id) values ($1)", [B])));
ok("denunciar pelo app", Array.isArray(await como(A, "insert into public.denuncia (alvo_id, motivo, trecho, canal) values ($1, 'spam', 'x', 'global:pt')", [B])));
ok("desbloquear", Array.isArray(await como(A, "delete from public.bloqueio where bloqueado_id = $1", [B])));
// O app nao escreve onde nao deve
for (const [n, sql, p] of [["ranking", "update public.jogador_publico set pontos = 9999", []], ["chat direto", "insert into public.chat_mensagem (canal, de_id, texto) values ('global:pt', $1, 'x')", [A]],
  ["partida", "insert into public.partida_pvp (atacante_id, semente, entradas, venceu) values ($1, 1, '[]', true)", [A]], ["defesa alheia", "select * from public.defesa_pvp where jogador_id <> $1", [A]],
  ["ordem", "update public.ordem set nome = 'x'", []], ["aplicar_acao", "select public.aplicar_acao($1, '{}', 0, gen_random_uuid(), 'x', '{}', '{}')", [A]],
  ["candidatos_pvp", "select * from public.candidatos_pvp($1, 0, 0, 999, 9)", [A]], ["ordens_abertas", "select * from public.ordens_abertas('pt', 9)", []]] as [string, string, unknown[]][]) {
  const x = await como(A, sql, p); ok("app barrado: " + n, typeof x === "string" || x.length === 0, x);
}
// Repeticao e conflito
const id = crypto.randomUUID(); const e = { jogador_id: A, id, tipo: "chat_enviar", args: ["global", "uma vez", "", "pt"] };
await tratar_acao(e, dep); const rep = await tratar_acao(e, dep);
ok("mesmo id nao repete", rep.corpo.repetida === true && ((await como(A, "select * from public.chat_mensagem where texto = 'uma vez'")) as unknown[]).length === 1, rep);
const dois = await Promise.all([agir(B, "sincronizar"), agir(B, "definir_titulo", ""), agir(B, "sincronizar")]); ok("acoes ao mesmo tempo", dois.every((x) => x.ok || x.status === 409), dois.map((x) => [x.ok, x.erro, x.status]));
r = await agir(B, "sair_ordem"); ok("B sai", r.ok, r);
r = await agir(A, "dissolver_ordem"); ok("A dissolve", r.ok, r);
console.log(falhas === 0 ? "E2E TUDO OK" : `E2E ${falhas} FALHA(S)`);
await srv.end();
await adm.end();
process.exit(falhas === 0 ? 0 : 1);
