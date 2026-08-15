#!/usr/bin/env bash
# Per-boot reconciliation: bring up PostgreSQL, ensure the dev database and
# role exist, then apply migrations. Tolerant of restarts and re-runs.
set -euo pipefail
cd "$(dirname "$0")/.."

# Start the Postgres cluster if it is not already running.
sudo pg_ctlcluster 16 main start 2>/dev/null || true

# Wait for Postgres to accept connections (up to ~30s).
for _ in $(seq 1 30); do
  if pg_isready -h localhost -p 5432 -U postgres >/dev/null 2>&1; then
    break
  fi
  sleep 1
done

# Ensure the postgres role password and the dev database exist (idempotent).
sudo -u postgres psql -tc "ALTER USER postgres PASSWORD 'postgres';" >/dev/null 2>&1 || true
if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='brightbean'" | grep -q 1; then
  sudo -u postgres createdb brightbean
fi

# Apply migrations against the local database.
# shellcheck disable=SC1091
. .venv/bin/activate
python manage.py migrate --noinput

echo "start.sh complete"
