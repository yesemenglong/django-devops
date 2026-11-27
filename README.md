# django-devops · 游戏服运维发布平台

基于 [django-vue-lyadmin](https://gitee.com/lybbn/django-vue-lyadmin) 3.2.8 二次开发的运维管理平台，通过 SaltStack 管理游戏区服：主机与证书管控、开服与批量部署、合服与迁移、WebSSH 终端、实时日志、系统监控与计划任务。

> **上线前必读**：本仓库是归档快照，包含明文口令、硬编码 `SECRET_KEY`、默认账号，且部分运维接口默认匿名可访问。**禁止直接暴露公网**，请先完成文末「安全加固清单」。

---

## 功能地图

| 分组 | 模块 | 说明 |
| --- | --- | --- |
| 运维定制 | `apps/salt_dev` | minion 列表、SaltKey 证书审批、命令采集与执行（salt-api） |
| | `apps/zones` | 区服列表、创区、批量部署、合服、移区、版本管理（读写 pillar / server_list） |
| | `apps/tailf` | WebSocket 推送批量部署日志 |
| | `apps/dashboard` | minion 状态 / 证书 / 本机 CPU、内存、磁盘图表 |
| | `apps/lywebsocket` | paramiko + xterm 的 WebSSH 终端 |
| 平台能力 | `mysystem` | 用户 / 部门 / 角色 / 菜单 / 按钮 / 字典 / 操作日志（RBAC + 部门数据域） |
| | `apps/lycrontab` | django-celery-beat 计划任务 |
| | `apps/lymonitor` | 本机系统指标采集 |
| | `apps/platformsettings` | 系统配置与图片上传 |
| 停用 / 示例 | `apps/logins`、`apps/lymessages` | 已在 settings 中注释停用 |
| | `views/mallManage` 等 | 上游框架示例页面，与本业务无关 |

## 技术栈

| 层 | 选型 |
| --- | --- |
| 后端 | Python ≥3.9、Django 4.0.8、DRF 3.14、SimpleJWT 5.2.1、Channels 3 + Daphne 3（WebSocket）、Celery 5.2 + django-celery-beat、Gunicorn |
| 前端 | Vue 3.2、vue-cli 5 (webpack 5)、Element Plus 2.3、Pinia、vue-router 4、axios、xterm 4、echarts 5、tinymce 5 |
| 存储 | MySQL/MariaDB 8（utf8mb4 + InnoDB，建议 READ-COMMITTED）、Redis 7（缓存 / 会话 / WS / Celery Broker 分库） |
| 部署 | Docker Compose、Nginx、supervisord |

## 目录结构

```
django-devops/
├── backend/                 # Django 源码（主副本）
│   ├── application/         # settings / urls / celery / asgi / wsgi + admin_conf.ini
│   ├── mysystem/            # RBAC 核心模型、登录、初始化命令
│   ├── apps/                # 11 个业务模块
│   ├── utils/               # ViewSet / 权限 / 中间件 / 响应 / 分页基类
│   ├── config.py            # 旧配置（已停用，见「配置」）
│   └── requirements_now*.txt
├── frontend/                # Vue 3 源码
│   └── src/{api,router,store,utils,views,components,config,locales}
├── docker_env/              # 部署栈（唯一真部署）
│   ├── docker-compose.yml   # web + redis + mysql，固定网段 172.19.19.0/24
│   ├── .env                 # 容器环境变量
│   ├── django/              # Dockerfile、entrypoint、supervisord、nginx、预构建 dist
│   └── files/backend/       # compose 实际挂载的后端副本
└── docker-compose.yml       # 开发用单服务脚手架（构建上下文错配，见「已知限制」）
```

## 快速开始

### 1. 本地开发

前置：MySQL 8（库 `test`、utf8mb4、InnoDB）、Redis、Python ≥3.9、Node.js。

```bash
# 后端：仓库没有 requirements.txt，用 requirements_now.txt
cd backend
pip install -r requirements_now.txt -i https://mirrors.aliyun.com/pypi/simple/
python manage.py makemigrations && python manage.py migrate
python manage.py init                 # 初始化菜单与权限；当前会 ImportError，见「已知限制」
python manage.py runserver 127.0.0.1:8000
```

```bash
# 前端（默认 http://127.0.0.1:8088）
cd frontend
npm install
npm start
npm run build                        # 产物 frontend/dist
```

```bash
# 终端 / 日志 WebSocket 需要 ASGI 服务（与 runserver 二选一，不能同端口）
daphne -b 0.0.0.0 -p 8000 --proxy-headers application.asgi:application
# 计划任务
celery -A application worker -B -l info
```

初始账号 `superadmin` / `123456`（**首次登录必须修改**）。接口文档：`/lyapi/`、`/lyredoc/`；业务接口统一前缀 `/api/`。

### 2. Docker 部署

真部署是 `docker_env/docker-compose.yml`（3 服务）；根目录的单服务 compose 仅供本地调试。

```bash
cd docker_env
docker compose up -d
```

前置条件：

- 宿主已部署 SaltStack，且存在 `/data/salt/pillar` 与 `/data/ProjectDM/group`；
- `192.168.123.130`（salt-api / rsync）与 `192.168.123.132`（游戏库）可达；
- 已准备 `admin:latest` 镜像（仓库无自动构建脚本，需按 `docker_env/web_base/Dockerfile` → `docker_env/django/Dockerfile` 两步手工构建并打 tag）。

> 按仓库现状启动后，8088 / 80 无监听、8090 会自代理回环、WebSocket 无服务。需先按「已知限制」修复端口与进程链。

## 配置

**这是本项目最容易踩坑的地方：配置有三套来源，实际生效的与文档不一致。**

| 文件 | 是否生效 | 说明 |
| --- | --- | --- |
| `backend/application/admin_conf.ini` | 生效（源码主副本） | `settings.py:20-21` 用 configparser 读取；salt-api、rsync、pillar、DB、Redis 全在这里 |
| `backend/config.py` | 已停用 | `settings.py:30` 的 `from config import *` 被注释；仅 `utils/server/windows.py` 仍引用 |
| `docker_env/files/backend/config.py` | 生效（容器挂载副本） | 该副本的 `settings.py:26` 是 `from config import *`，只读这里 |
| `docker_env/.env` | 基本无效 | entrypoint 用 22 条 sed 注入 `admin_conf.ini`，但挂载副本不读 ini，改 `.env` 不会生效 |

三份 `settings.py` / `admin_conf.ini` 内容互不相同（md5 全不同）。**改配置前先确认跑的是哪一份**；长期应统一到环境变量，并以 `backend/` 为唯一源码源。

另：`backend/README.md` 提到的 `requirements.txt` 并不存在；`requirements_now.txt` / `now2` / `now3` / `linux` 四份并存，后三份锁定 Django 4.0.8。

## 认证与接口约定

| 项 | 值 |
| --- | --- |
| 登录 / 刷新 | `POST /api/token/`、`POST /api/token/refresh/`（验证码路由 `/api/captcha/` 已注释） |
| 请求头 | `Authorization: JWT <token>` |
| Token | access 7 天 / refresh 15 天，开启刷新轮换 |
| 登录失效 | 响应体 `code = 4001`，前端清 localStorage 并跳登录 |
| 权限 | 角色 × 菜单按钮（`MenuButton.api/method` 正则匹配）+ 部门数据域（`data_range`） |
| WebSocket | `/ws/webssh/`、`/ws/log/`，子协议 `JWTLYADMIN, JWTlybbn<token>` |
| 统一响应 | `{code, data, msg}`，分页参数 `limit` / `page` |

## 安全加固清单（上线前必做）

- [ ] `DEFAULT_PERMISSION_CLASSES` 改 `IsAuthenticated`，并给 `salt_dev` / `zones` / `dashboard` / `tailf` 显式挂 `CustomPermission`
- [ ] `asgi.py` 启用已实现的 `JwtAuthMiddlewareStack`，`TerminalConsumer.connect` 校验用户与权限
- [ ] `mysystem/views/user.py:120` 的 `update(**request.data)` 改为字段白名单（当前可自提权）
- [ ] 删除 `login.vue` 默认口令与明文密码 cookie；恢复验证码与登录限速
- [ ] 从 git 移除 `.env`、`config.py`、`admin_conf.ini`、`lyadmin_db.sql`，轮换全部口令与 `SECRET_KEY`
- [ ] `DEBUG=False`、`ALLOWED_HOSTS` 白名单、收敛 CORS、关闭或加鉴权 Swagger
- [ ] 删除 `vue.config.js:37` 的 `config.devtool='source-map'`（生产源码泄露）
- [ ] DB 3306 / Redis 6379 仅绑定 `127.0.0.1`；Salt 命令结果经 DOMPurify 后再渲染

## 已知限制

1. **部署链路未打通**：nginx 未纳入 supervisord；8090 被 nginx 与 gunicorn 抢占且 `proxy_pass 127.0.0.1:8090` 自代理成环；`/xpgg-api/` 指向无人监听的 8000；8088 与 80 无监听；`daphne` 全仓无调用点，WebSSH / 日志 WS 不可用。
2. **三份配置副本漂移**：`docker_env/files/backend` 生效副本缺少 `SITE_SALT_API_URL` / `PILLAR_PATH` / `SERVER_LIST_PATH` 等定义，按当前 compose 挂载运行，Salt 与区服模块取不到配置。
3. **前端请求去向不对**：`frontend/src/config/index.js:2,10` 的生产 `API_URL` 指向上游官方域名 `django-vue3-lyadmin.lybbn.cn`；预构建 `dist` 不含 nginx 期待的 `/xpgg-api/` 前缀。
4. **初始化链路已断**：`mysystem/initialize.py` 导入了不存在的模型，`manage.py init` 会 ImportError；可改为直接导入 `lyadmin_db.sql` 或先修该导入。
5. **依赖老化**：Django 4.0 系列已于 2023-04-01 结束官方支持，整批依赖停留在 2022 年；sourcemap 配置冲突、tailf 硬编码绝对路径等问题待修。
6. **仓库形态**：git 仅 2 次提交、无历史；`docker_env` 约 367 MB，含 MySQL 数据文件与预构建产物，属归档快照而非可复现工程。

## 相关文档

- `backend/README.md` — 上游 lyadmin 后端部署说明（MySQL 隔离级别、Celery、Daphne）
- `frontend/README.md` — 上游前端框架说明
- `docker_env/.env`、`backend/application/admin_conf.ini` — 实际配置值
