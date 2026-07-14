#!/usr/bin/env bash
set -Eeuo pipefail

REMOTE_HOST="${REMOTE_HOST:-nmcp@postgresql.lab}"
REMOTE_DB="${REMOTE_DB:-datarun_meta}"
LOCAL_CONTAINER="${LOCAL_CONTAINER:-datarun_meta_mirror_pg18}"
LOCAL_DB="${LOCAL_DB:-datarun_meta}"
EXCHANGE_ROOT="${EXCHANGE_ROOT:-/mnt/windows-csystem-disk/datarun-mirror-refresh}"
EXCHANGE_MOUNT="${EXCHANGE_MOUNT:-/mnt/windows-csystem-disk}"
CLIENT_IMAGE="${CLIENT_IMAGE:-postgis/postgis:18-3.6}"
RESTORE_JOBS="${RESTORE_JOBS:-4}"

if [[ "${1:-}" == "--help" ]]; then
  printf '%s\n' \
    'Refresh the disposable local datarun_meta lab from postgresql.lab.' \
    'Excludes airbyte_internal and all extensions except plpgsql/postgis.' \
    'Set ASSUME_YES=1 to skip the replacement prompt.'
  exit 0
fi
[[ $# == 0 ]] || { printf 'unknown argument\n' >&2; exit 2; }

stamp="$(date -u +%Y%m%dT%H%M%SZ)"
exchange_dir="$EXCHANGE_ROOT/$stamp"
archive_name="${REMOTE_DB}_${stamp}.dump"
archive="$exchange_dir/$archive_name"
partial="$archive.partial"
toc="$(mktemp)"
trap 'rm -f "$toc"' EXIT

mountpoint -q "$EXCHANGE_MOUNT" || {
  printf 'auxiliary exchange disk is not mounted: %s\n' "$EXCHANGE_MOUNT" >&2
  exit 1
}
mkdir -p "$exchange_dir"

mapfile -t excluded_extensions < <(
  ssh -o BatchMode=yes "$REMOTE_HOST" \
    "sudo -u postgres psql -X -d '$REMOTE_DB' -Atqc \"SELECT extname FROM pg_extension WHERE extname NOT IN ('plpgsql','postgis') ORDER BY extname;\""
)

dump_command="sudo -u postgres pg_dump -Fc --no-owner --no-privileges --exclude-schema=airbyte_internal"
for extension in "${excluded_extensions[@]}"; do
  [[ "$extension" =~ ^[A-Za-z0-9_]+$ ]] || { printf 'unsafe extension name\n' >&2; exit 1; }
  dump_command+=" --exclude-extension=$extension"
done
dump_command+=" -d $REMOTE_DB"

printf 'Dumping remote database to the auxiliary exchange disk...\n'
ssh -o BatchMode=yes -o ServerAliveInterval=30 -o ServerAliveCountMax=6 \
  "$REMOTE_HOST" "$dump_command" >"$partial"
mv "$partial" "$archive"

docker run --rm -v "$exchange_dir:/backup:ro" "$CLIENT_IMAGE" \
  pg_restore -l "/backup/$archive_name" >"$toc"
grep -q 'EXTENSION - postgis' "$toc" || { printf 'postgis missing from dump\n' >&2; exit 1; }
grep -Eiq 'airbyte_internal|EXTENSION - (pg_cron|pg_ivm)' "$toc" && {
  printf 'excluded content found in dump\n' >&2
  exit 1
}

if [[ "${ASSUME_YES:-0}" != 1 ]]; then
  read -r -p "Replace local $LOCAL_DB? [y/N] " answer
  if [[ "$answer" != y && "$answer" != Y ]]; then
    rm -f "$archive"
    rmdir "$exchange_dir" 2>/dev/null || true
    exit 0
  fi
fi

docker exec "$LOCAL_CONTAINER" dropdb --force -U postgres "$LOCAL_DB"
docker exec "$LOCAL_CONTAINER" createdb -U postgres -T template0 "$LOCAL_DB"

docker run --rm --network host -v "$exchange_dir:/backup:ro" "$CLIENT_IMAGE" \
  pg_restore -h 127.0.0.1 -p 5456 -U postgres -d "$LOCAL_DB" \
  --jobs="$RESTORE_JOBS" --exit-on-error --no-owner --no-privileges \
  "/backup/$archive_name"

valid="$(docker exec "$LOCAL_CONTAINER" psql -U postgres -d "$LOCAL_DB" -Atqc "
SELECT
  (SELECT array_agg(extname::text ORDER BY extname) = ARRAY['plpgsql','postgis'] FROM pg_extension)
  AND to_regnamespace('airbyte_internal') IS NULL
  AND to_regclass('public.activity') IS NOT NULL
  AND to_regclass('public.data_submission') IS NOT NULL
  AND to_regclass('public.events') IS NOT NULL
  AND to_regclass('public.tall_canonical') IS NOT NULL;
")"
[[ "$valid" == t ]] || { printf 'local validation failed; dump retained at %s\n' "$archive" >&2; exit 1; }

data_dir="$(docker exec "$LOCAL_CONTAINER" psql -U postgres -d "$LOCAL_DB" -Atqc 'SHOW data_directory;')"
database_oid="$(docker exec "$LOCAL_CONTAINER" psql -U postgres -d postgres -Atqc "SELECT oid FROM pg_database WHERE datname='$LOCAL_DB';")"
created_at="$(docker exec "$LOCAL_CONTAINER" stat -c '%w' "$data_dir/base/$database_oid")"

rm -f "$archive"
rmdir "$exchange_dir" 2>/dev/null || true

printf 'Local mirror refreshed successfully.\n'
printf 'Database directory created: %s\n' "$created_at"
