#!/usr/bin/env bash
# Idempotent dependency refresh for Brightbean Studio. Runs after the repo is
# checked out. Safe to run repeatedly and against cached/snapshot state.
set -euo pipefail
cd "$(dirname "$0")/.."

# System packages the Cursor base image lacks: PostgreSQL (the test suite and
# the default dev DATABASE_URL both target Postgres), media libs, and the
# Python/psycopg build toolchain. Guarded so reruns are fast.
need_apt=0
command -v psql >/dev/null 2>&1 || need_apt=1
command -v ffmpeg >/dev/null 2>&1 || need_apt=1
dpkg -s libpq-dev >/dev/null 2>&1 || need_apt=1
dpkg -s python3-venv >/dev/null 2>&1 || need_apt=1
if [ "$need_apt" -eq 1 ]; then
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    postgresql postgresql-contrib libpq-dev gcc ffmpeg python3-venv python3-dev
fi

# Python virtualenv + pinned dependencies.
python3 -m venv .venv
# shellcheck disable=SC1091
. .venv/bin/activate
pip install --upgrade pip
pip install -r requirements.txt

# Tailwind theme build (django-tailwind expects the compiled stylesheet).
(cd theme/static_src && npm ci && npm run build)

# Local, gitignored env file. Generate throwaway dev secrets on first run; the
# default DATABASE_URL already points at the local Postgres started in start.sh.
if [ ! -f .env ]; then
  cp .env.example .env
  SK=$(python3 -c "import secrets; print(secrets.token_urlsafe(50))")
  SALT=$(python3 -c "import secrets; print(secrets.token_urlsafe(32))")
  sed -i "s|^SECRET_KEY=.*|SECRET_KEY=${SK}|" .env
  sed -i "s|^ENCRYPTION_KEY_SALT=.*|ENCRYPTION_KEY_SALT=${SALT}|" .env
  # .env.example uses the Docker media path; local/cloud agents should use the repo.
  sed -i "s|^MEDIA_ROOT=.*|MEDIA_ROOT=|" .env
fi

echo "install.sh complete"
