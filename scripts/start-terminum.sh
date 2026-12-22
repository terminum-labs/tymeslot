set -eu
: "${DATABASE_URL:?Attach PostgreSQL}"

attempt=0
until pg_isready -d "$DATABASE_URL" >/dev/null 2>&1; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 30 ]; then
        echo 'PostgreSQL is not ready' >&2
        exit 1
    fi
    sleep 1
done

export LEGACY_SESSION_KEY="${SECRET_KEY_BASE:-}"
export LEGACY_DATA_KEY="${DATA_ENCRYPTION_KEY:-}"
if [ -n "${PHX_HOST:-}" ]; then
    export LEGACY_PUBLIC_ORIGIN="${URL_SCHEME:-https}://$PHX_HOST${URL_PORT:+:$URL_PORT}"
fi
export SECRET_KEY_BASE="${SECRET_KEY_BASE:-$(openssl rand -base64 64 | tr -d '\n')}"
if [ -z "$(printf '%s' "${DATA_ENCRYPTION_KEYS:-}" | tr -d '[:space:],')" ]; then
    export DATA_ENCRYPTION_KEY="${DATA_ENCRYPTION_KEY:-$(openssl rand -base64 48)}"
fi
settings="$(bin/tymeslot eval 'Tymeslot.Release.migrate(); Tymeslot.Release.initialize_terminum()')"
read -r SECRET_KEY_BASE DATA_ENCRYPTION_KEY TYMESLOT_PUBLIC_ORIGIN TYMESLOT_SETUP_PENDING <<EOF
$(printf '%s\n' "$settings" | sed -n 's/^TERMINUM_SETTINGS //p')
EOF
test -n "$SECRET_KEY_BASE" && test -n "$DATA_ENCRYPTION_KEY" || exit 1
if [ "$DATA_ENCRYPTION_KEY" = "-" ]; then
    DATA_ENCRYPTION_KEY="$LEGACY_DATA_KEY"
fi
printf '%s\n' "$settings" | sed -n '/^Open \/api\/setup-owner to claim Tymeslot\.$/p; /^Tymeslot setup code: /p'
export SECRET_KEY_BASE DATA_ENCRYPTION_KEY TYMESLOT_PUBLIC_ORIGIN TYMESLOT_SETUP_PENDING
exec bin/tymeslot start
