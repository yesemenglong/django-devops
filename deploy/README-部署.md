# django-devops 部署说明（192.168.52.135）

> 部署时间：2026-11-27　部署方式：Docker Compose（全容器化）
> 部署目录：`/data/www/django-devops`

## 1. 访问信息

| 项 | 值 |
|---|---|
| 前端地址 | http://192.168.52.135:8088/ |
| 后端 API | http://192.168.52.135:8088/api/（nginx 反代到 dd-app:8000） |
| 默认账号 | `superadmin` / `123456`（由 `manage.py init` 生成，**请立即修改**） |
| 其他账号 | `admin`（is_staff，非超管）、`test` |
| 接口文档 | http://192.168.52.135:8088/lyapi/ （静态资源需 Django 侧提供，见"已知限制"） |

只对外开放 8088。MySQL(13306)、Redis(16379)、daphne(8090) 均绑定 `127.0.0.1`，容器外不可直接访问。

## 2. 组件与端口

| 容器 | 镜像 | 端口 | 说明 |
|---|---|---|---|
| dd-web | nginx:1.28-alpine | 8088→80 | 前端静态 + `/api/`、`/ws/`、`/media/` 反代 |
| dd-app | django-devops-app（本地构建） | 127.0.0.1:8090→8000 | supervisord 托管 daphne(ASGI) + celery worker/beat |
| dd-mysql | mysql:8.4.11 | 127.0.0.1:13306→3306 | 库名 `test`，utf8mb4，首次启动自动导入 `build/backend/lyadmin_db.sql` 基线 |
| dd-redis | redis:7.4.11-alpine | 127.0.0.1:16379→6379 | celery broker(database 10) / channel layer / 缓存 |

Docker 网络：`dd_net`，子网 `172.28.10.0/24`（与宿主机已有 cloudops 网段隔离）。

## 3. 目录结构

```
/data/www/django-devops
├── docker-compose.yml
├── .env                     # 唯一密码真源（MYSQL_PASSWORD / REDIS_PASSWORD）
├── build/                   # 镜像构建上下文
│   ├── Dockerfile
│   ├── requirements_app.txt
│   ├── admin_conf.ini       # 带 __MYSQL_PASSWORD__ 占位符，entrypoint 注入
│   ├── entrypoint.sh        # 等库 → migrate → collectstatic → init → supervisord
│   ├── supervisord.conf
│   └── backend/             # backend/ 源码副本（含下述 3 处部署 patch + lyadmin_db.sql 数据库基线）
├── web/
│   ├── nginx.conf
│   └── conf.d/server.conf
├── dist/                    # 前端产物（API 地址已改为相对 /api/）
└── data/                    # mysql、redis 持久化，logs、media 挂载
```

## 4. 与仓库源码的差异（重要）

部署副本对源码做了 3 处最小改动，原仓库文件未动：

1. `application/__init__.py`：启用 `pymysql.install_as_MySQLdb()`，用 PyMySQL 替代需要编译的 mysqlclient。
2. `application/settings.py`：`DEBUG = False`（原值为 `locals().get("DEBUG", True)`，恒为 True）。
3. `mysystem/initialize.py`：跳过已下线模块 `apps.lymessages`、`LunbotuManage`、`OtherManage` 的种子数据；这三处模型在现仓库中已删除/注释，原样执行 `manage.py init` 会 ImportError。

此外 `admin_conf.ini` 为容器专用版本：MySQL/Redis 指向容器服务名，salt-api 指向 `https://192.168.52.135:8080`（本机 salt-api，pam 账号 `saltapi`），`PILLAR_PATH=/home/salt/pillar/` 直接读写宿主机 salt master 的 pillar 目录（compose 已挂载），`SERVER_LIST_PATH` 仍指向容器内 `/data/ProjectDM/group/`。

## 4.1 数据库基线（lyadmin_db.sql）

`build/backend/lyadmin_db.sql` 是从**当前运行库 dd-mysql/test** 完整 dump 出来的基线（1.6MB，47 张表），已包含部署后配置好的一切：

- 区服管理 / Salt管理 两组的 11 个菜单（`zz-zone-*`、`zz-salt-*`）
- 菜单按钮权限、角色-菜单绑定、系统配置、消息模板等
- `MinionList` / `SaltKeyList` 里已同步的 minion `game` 记录
- 已删掉商城/订单/财务三块，以及对应的角色绑定与按钮权限

docker-compose 已把该文件挂到 mysql 的 `/docker-entrypoint-initdb.d/01-lyadmin_db.sql`，**首次启动（data/mysql 为空）时自动导入**，无需再手工配菜单、同步 salt key。

重新导出基线（在运行中的环境执行，然后覆盖本地同名文件并同步到服务器）：

```bash
docker exec dd-mysql mysqldump -uroot -pDdMysql2026pwd \
  --single-transaction --no-tablespaces --skip-comments \
  --default-character-set=utf8mb4 --set-gtid-purged=OFF test > lyadmin_db.sql
```

注意：`./data/mysql` 已有数据时 entrypoint **不会**重复导入（MySQL 官方镜像只在数据目录为空时初始化）。要在已有环境重放基线，需先 `docker compose down && rm -rf ./data/mysql` 再 `up -d`。

## 5. 常用运维命令

```bash
cd /data/www/django-devops
docker compose ps                       # 状态
docker compose logs -f app              # 应用日志
docker exec dd-app supervisorctl status # daphne / celery 进程
docker exec dd-app supervisorctl restart daphne
docker compose restart app              # 重启（entrypoint 会重新 migrate/init，幂等）
docker compose down && docker compose up -d
docker compose build app && docker compose up -d app   # 改代码后重建
```

日志文件：`/data/www/django-devops/data/logs/{daphne,celery}.log`（同时 stdout 进 docker logs）。
数据库：`docker exec -it dd-mysql mysql -uroot -pDdMysql2026pwd test`

## 6. 已知限制

1. **Salt 控制面已接通**：本机 salt-master(3005.5) + salt-api(8080) 已启用自启，minion `game`（本机）key 已接受，实测 `salt 'game' test.ping` → True，平台 `/api/saltstack/salt-exe/` 执行正常（需带 `tgt_type` 与 `arg: []`）。`GAME_DATABASE_IP` 已改为 `192.168.52.135`，3306 网络可达，但账号/库名仍沿用原游戏库配置，需对方授权。`/api/minion_id_list/` 为空，需先在平台执行一次 salt key 同步。
2. **无 HTTPS**：8088 为明文 HTTP，token 在 localStorage。
3. **Swagger 静态资源**：`/static/` 优先由 nginx 提供前端产物，缺失的回落 Django；因 `DEBUG=False` 且未装 whitenoise，`/lyapi/` 页面 CSS 可能 404。
4. **默认口令**：`superadmin/123456`、MySQL/Redis 口令在 `.env` 中，投产前必须更换。
5. **安全基线未收敛**：本项目自带的权限缺陷（`salt_dev`/`zones`/`dashboard` 无鉴权、`salt-exe` 可匿名调用、`user_info` 可全字段改写）在本次部署中**原样保留**，仅限内网使用。详见上一轮代码分析。

## 7. 回滚

```bash
cd /data/www/django-devops && docker compose down
# 数据在 ./data 下，保留目录即可重新 up
```
