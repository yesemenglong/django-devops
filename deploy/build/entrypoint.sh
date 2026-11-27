#!/bin/sh
set -e

CONF=/data/www/backend/application/admin_conf.ini

: "${MYSQL_PASSWORD:?MYSQL_PASSWORD is required}"
: "${REDIS_PASSWORD:?REDIS_PASSWORD is required}"

# 用运行时环境变量填充配置占位符（.env 为唯一真源）
sed -i "s#__MYSQL_PASSWORD__#${MYSQL_PASSWORD}#g; s#__REDIS_PASSWORD__#${REDIS_PASSWORD}#g" "$CONF"

echo "[startup] waiting for mysql:3306 ..."
python - <<'PY'
import socket, sys, time
for i in range(90):
    try:
        socket.create_connection(("mysql", 3306), 2).close()
        print("[startup] mysql is ready")
        break
    except OSError:
        time.sleep(2)
else:
    sys.exit("[startup] mysql not reachable")
PY

echo "[startup] waiting for redis:6379 ..."
python - <<'PY'
import socket, sys, time
for i in range(60):
    try:
        socket.create_connection(("redis", 6379), 2).close()
        print("[startup] redis is ready")
        break
    except OSError:
        time.sleep(2)
else:
    sys.exit("[startup] redis not reachable")
PY

cd /data/www/backend

echo "[startup] migrate ..."
python manage.py migrate --noinput

echo "[startup] collectstatic ..."
python manage.py collectstatic --noinput || echo "[startup] collectstatic skipped"

echo "[startup] seed data (idempotent) ..."
python manage.py init || echo "[startup] init failed, continue"

echo "[startup] starting supervisord ..."
exec supervisord -n -c /etc/supervisord.conf
