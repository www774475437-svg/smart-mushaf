#!/usr/bin/env bash
# ينشر الموقع على Cloudflare: القاعدة، ثم الموقع (Pages)، ثم العامل الذي يعمل كل دقيقة.
# يحتاج CLOUDFLARE_API_TOKEN و CLOUDFLARE_ACCOUNT_ID، ومعهما OWNERS (وما وُجد من SALMAN_EMAIL و RESEND_KEY و FCM_SA).
set -euo pipefail
cd "$(dirname "$0")"; NAME=ajwiba; npm i --silent
[ ! -f .dev.vars ] || { echo "ملف التجربة المحلية لا يُنشر"; mv .dev.vars /tmp/; }
db() { npx wrangler d1 list --json | jq -r ".[]|select(.name==\"$NAME\")|.uuid"; }
ID=$(db); [ -n "$ID" ] || { npx wrangler d1 create $NAME >/dev/null; ID=$(db); }; [ -n "$ID" ]
npx wrangler pages project list --json | jq -e ".[]|select((.\"Project Name\"//.name)==\"$NAME\")" >/dev/null || npx wrangler pages project create $NAME --production-branch main
rm -rf out && mkdir -p out/cron && cp -r public out/public
npx esbuild src/index.js --bundle --format=esm --outfile=out/public/_worker.js --log-level=warning
npx esbuild src/cron.js --bundle --format=esm --outfile=out/cron/cron.js --log-level=warning
SITE=${SITE_URL:-https://$NAME.pages.dev}
VARS=$(sed -n '/^\[vars\]/,/^$/p' wrangler.toml | sed "s|^SITE_URL = .*|SITE_URL = \"$SITE\"|")
D1=$(printf '[[d1_databases]]\nbinding = "DB"\ndatabase_name = "%s"\ndatabase_id = "%s"\n' $NAME "$ID")
printf 'name = "%s"\npages_build_output_dir = "public"\ncompatibility_date = "2026-10-01"\n\n%s\n\n%s\n' $NAME "$VARS" "$D1" > out/wrangler.toml
printf 'name = "%s-cron"\nmain = "cron.js"\ncompatibility_date = "2026-10-01"\nworkers_dev = false\n\n%s\n\n%s\n\n[triggers]\ncrons = ["* * * * *"]\n\n[observability]\nenabled = true\n' $NAME "$VARS" "$D1" > out/cron/wrangler.toml
npx wrangler d1 execute $NAME --remote -y -c out/cron/wrangler.toml --file schema.sql >/dev/null
for k in OWNERS SALMAN_EMAIL RESEND_KEY FCM_SA APPLE_TEAM; do v="${!k:-}"; [ -z "$v" ] || { printf '%s' "$v" | npx wrangler pages secret put $k --project-name $NAME >/dev/null; echo "$k: حُفظ"; }; done
(cd out && npx wrangler pages deploy public --project-name $NAME --branch main | tail -3)
(cd out/cron && npx wrangler deploy | tail -3)
for k in RESEND_KEY FCM_SA; do v="${!k:-}"; [ -z "$v" ] || (cd out/cron && printf '%s' "$v" | npx wrangler secret put $k >/dev/null); done
curl -fsS "$SITE/api/config"; echo
