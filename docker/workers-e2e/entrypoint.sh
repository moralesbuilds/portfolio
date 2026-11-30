#!/bin/sh
# Starts every worker under apps/* in a single `wrangler dev` process.
# The web app is the primary worker (listens on $PORT); any other worker
# found in apps/*/wrangler.jsonc is registered alongside it so they can talk
# to each other through service bindings and share the same local D1/R2 state.

set -eu

PORT="${PORT:-3000}"
WEB_DIR=/app/apps/web

if [ ! -f "$WEB_DIR/.dev.vars" ]; then
  cat > "$WEB_DIR/.dev.vars" <<VARS
BASE_URL=${BASE_URL}
TURNSTILE_SECRET=${TURNSTILE_SECRET}
CONTACT_FORM_SALT=${CONTACT_FORM_SALT}
RESEND_API_KEY=${RESEND_API_KEY}
VARS
fi

set -- -c "$WEB_DIR/wrangler.jsonc"
for cfg in /app/apps/*/wrangler.jsonc /app/apps/*/wrangler.json /app/apps/*/wrangler.toml; do
  [ -e "$cfg" ] || continue
  [ "$cfg" = "$WEB_DIR/$(basename "$cfg")" ] && continue
  set -- "$@" -c "$cfg"
done

cd "$WEB_DIR"
exec pnpm exec wrangler dev "$@" --ip 0.0.0.0 --port "$PORT" --persist-to "$WEB_DIR/.wrangler/state"
