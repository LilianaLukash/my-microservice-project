#!/bin/sh
set -eu

python <<'PY'
import os
import sys
import time

import psycopg2

host = os.environ.get("POSTGRES_HOST", "db")
port = os.environ.get("POSTGRES_PORT", "5432")
name = os.environ.get("POSTGRES_DB", "django_db")
user = os.environ.get("POSTGRES_USER", "django_user")
password = os.environ.get("POSTGRES_PASSWORD", "django_password")

for attempt in range(1, 31):
    try:
        conn = psycopg2.connect(
            dbname=name,
            user=user,
            password=password,
            host=host,
            port=port,
            connect_timeout=3,
        )
        conn.close()
        print(f"PostgreSQL is ready at {host}:{port}", flush=True)
        break
    except psycopg2.OperationalError as exc:
        print(f"Waiting for PostgreSQL ({attempt}/30): {exc}", flush=True)
        time.sleep(1)
else:
    sys.exit("PostgreSQL did not become available in time")
PY

python manage.py migrate --noinput
exec python manage.py runserver 0.0.0.0:8000
