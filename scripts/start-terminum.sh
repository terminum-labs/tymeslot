set -eu
: "${DATABASE_URL:?Attach PostgreSQL}" "${PHX_HOST:?Set the public hostname}"
: "${SECRET_KEY_BASE:?Inject a durable generated session secret}"
: "${DATA_ENCRYPTION_KEY:?Inject a durable generated data key}"
: "${TYMESLOT_OWNER_PASSWORD:?Inject a generated owner password}"

attempt=0
until pg_isready -d "$DATABASE_URL" >/dev/null 2>&1; do
    attempt=$((attempt + 1))
    if [ "$attempt" -ge 30 ]; then
        echo 'PostgreSQL is not ready' >&2
        exit 1
    fi
    sleep 1
done

bin/tymeslot eval 'Tymeslot.Release.migrate(); Tymeslot.Release.provision_terminum_owner()'
exec bin/tymeslot start
