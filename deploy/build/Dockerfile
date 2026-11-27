FROM python:3.9-slim-bullseye

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    TZ=Asia/Shanghai \
    LANG=C.UTF-8

WORKDIR /data/www/backend

COPY requirements_app.txt /tmp/requirements_app.txt
RUN pip install --no-cache-dir -r /tmp/requirements_app.txt \
        -i https://mirrors.aliyun.com/pypi/simple \
        --trusted-host mirrors.aliyun.com

COPY backend/ /data/www/backend/
COPY admin_conf.ini /data/www/backend/application/admin_conf.ini
COPY supervisord.conf /etc/supervisord.conf
COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN mkdir -p /data/www/backend/logs /data/www/backend/media /data/www/backend/static \
        /data/salt/pillar /data/ProjectDM/group \
 && printf 'game:\n  zones: {}\n  zones_wait: {}\n' > /data/salt/pillar/game.sls \
 && printf '{"servers": [], "games": []}\n' > /data/ProjectDM/group/server_list.json \
 && sed -i 's/\r$//' /usr/local/bin/entrypoint.sh \
 && chmod +x /usr/local/bin/entrypoint.sh \
 && ln -sf /usr/share/zoneinfo/Asia/Shanghai /etc/localtime

EXPOSE 8000

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
