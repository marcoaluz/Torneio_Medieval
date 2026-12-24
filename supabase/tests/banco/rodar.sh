#!/usr/bin/env bash
# Sobe um PostgreSQL descartavel, aplica as migracoes e roda e2e.ts contra ele.
# Precisa de PostgreSQL 15+ e Node 22+ (Linux). Nada vai para o Supabase.
set -euo pipefail
cd "$(dirname "$0")/../../.."
BIN="${TM_PG_BIN:-$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | tail -1)}"
PORTA="${TM_PG_PORTA:-5499}"
DIR="$(mktemp -d /var/tmp/tm_pg.XXXXXX)"
# O PostgreSQL se recusa a rodar como root: usa o usuario postgres nesse caso.
como() { if [ "$(id -u)" = 0 ]; then su postgres -c "$1"; else bash -c "$1"; fi; }
[ "$(id -u)" = 0 ] && chown postgres "$DIR"
trap 'como "$BIN/pg_ctl -D $DIR/d -m immediate stop" >/dev/null 2>&1 || true; rm -rf "$DIR" "$DIR.npm"' EXIT
como "$BIN/initdb -D $DIR/d -A trust -U postgres >/dev/null && $BIN/pg_ctl -D $DIR/d -o '-p $PORTA -k $DIR -c listen_addresses=127.0.0.1' -l $DIR/log -w start >/dev/null"
SQL=(psql -h 127.0.0.1 -p "$PORTA" -U postgres -v ON_ERROR_STOP=1 -q)
"${SQL[@]}" -f supabase/tests/banco/base.sql
for m in contas_e_save metricas servidor_completo push; do
	# pg_cron e pg_net so existem no Supabase
	sed 's/^create extension.*pg_\(cron\|net\).*$//' supabase/migrations/*_"$m".sql | "${SQL[@]}" && echo "migracao $m ok"
done
mkdir -p "$DIR.npm" && npm --prefix "$DIR.npm" install --silent --no-audit --no-fund pg >/dev/null
TM_PG_PORTA="$PORTA" TM_NODE_MODULES="$DIR.npm" node --experimental-strip-types --no-warnings supabase/tests/banco/e2e.ts
# Por ultimo, a trava que tira a escrita do app
"${SQL[@]}" < supabase/migrations/*_economia_so_servidor.sql && echo "migracao economia_so_servidor ok"
