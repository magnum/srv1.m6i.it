#!/usr/bin/env bash
set -uo pipefail

BACKUP_DIR="/data/pg-backups"
URLS_FILE="/root/pg-backups.urls"
DAY="$(date +%Y%m%d)"

mkdir -p "$BACKUP_DIR"
fail=0

while IFS= read -r line || [ -n "$line" ]; do
  # salta righe vuote e commenti
  [[ -z "${line//[[:space:]]/}" || "$line" =~ ^[[:space:]]*# ]] && continue

  # primo campo = container, campi successivi = database
  IFS=',' read -ra parts <<< "$line"
  container="$(echo "${parts[0]}" | xargs)"
  dbs=("${parts[@]:1}")

  if [[ -z "$container" || ${#dbs[@]} -eq 0 ]]; then
    echo "riga ignorata (formato non valido): $line" >&2
    continue
  fi

  if ! docker inspect -f '{{.State.Running}}' "$container" 2>/dev/null | grep -q true; then
    echo "ERRORE: container '$container' non in esecuzione" >&2
    fail=1
    continue
  fi

  for db in "${dbs[@]}"; do
    db="$(echo "$db" | xargs)"
    [[ -z "$db" ]] && continue

    dest_dir="$BACKUP_DIR/$container/$DAY"
    mkdir -p "$dest_dir"
    out="$dest_dir/${db}.dump"
    printf 'dump %s/%s -> %s ... ' "$container" "$db" "$out"

    if docker exec "$container" sh -c \
        'PGPASSWORD="${POSTGRES_PASSWORD:-}" pg_dump -Fc --no-owner --no-privileges -U "${POSTGRES_USER:-postgres}" "$1"' \
        _ "$db" > "$out"; then
      echo "ok: $(du -h "$out" | cut -f1)"
    else
      echo "ERRORE"
      rm -f "$out"
      fail=1
    fi
  done
done < "$URLS_FILE"

# retention: tiene solo l'ultimo mese, cancellando le cartelle-data più vecchie
CUTOFF="$(date -d '1 month ago' +%Y%m%d)"
for cdir in "$BACKUP_DIR"/*/; do
  [[ -d "$cdir" ]] || continue
  for ddir in "$cdir"*/; do
    [[ -d "$ddir" ]] || continue
    dname="$(basename "$ddir")"
    [[ "$dname" =~ ^[0-9]{8}$ ]] || continue   # solo cartelle yyyymmdd
    if [[ "$dname" < "$CUTOFF" ]]; then
      echo "retention: rimuovo $ddir"
      rm -rf "$ddir"
    fi
  done
done

exit $fail
