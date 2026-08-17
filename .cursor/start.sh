#!/usr/bin/env bash
# Per-boot reconciliation: bring up PostgreSQL, ensure the dev/test databases
# and role exist, then apply migrations. Tolerant of restarts and re-runs.
set -euo pipefail
cd "$(dirname "$0")/.."

cluster_ver="$(ls /etc/postgresql 2>/dev/null | sort -V | tail -n 1 || true)"
if [ -n "${cluster_ver}" ]; then
  sudo pg_ctlcluster "${cluster_ver}" main start 2>/dev/null || true
fi

# Wait for Postgres to accept connections (up to ~30s).
for _ in $(seq 1 30); do
  if sudo -u postgres pg_isready >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# Ensure the postgres role password and the dev/test databases exist (idempotent).
sudo -u postgres psql -v ON_ERROR_STOP=1 -c "ALTER USER postgres WITH PASSWORD 'postgres';" >/dev/null
for db in brightbean brightbean_test; do
  if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='${db}'" | grep -q 1; then
    sudo -u postgres createdb "${db}"
  fi
done

# Apply migrations against the local database.
# shellcheck disable=SC1091
. .venv/bin/activate
python manage.py migrate --noinput

echo "start.sh complete"
