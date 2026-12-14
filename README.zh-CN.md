# DeepSeek Harness Docker

[English](README.md) | **简体中文**

[DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)（`@deepseek-ai/dsh`）的独立容器镜像。它将官方 npm 包封装为可自托管、状态可持久化的 Web UI，支持 `linux/amd64` 和 `linux/arm64`。

本仓库只包含容器封装，不内置、分叉或修改 DSH，也不是 DeepSeek 官方发行版。DSH 仍是开发者预览版软件；向其他用户开放前，请阅读其[安全说明](https://github.com/deepseek-ai/deepseek-harness/blob/master/SAFETY.zh.md)。

## 快速开始

任选以下一种方式。两种方式默认都只把 Web UI 发布到宿主机回环接口、使用持久卷保存数据，后续设置步骤也相同。

### 方式一：docker run

直接运行已发布的镜像：

```sh
docker run -d \
  --name deepseek-harness \
  --restart unless-stopped \
  --security-opt no-new-privileges:true \
  -p 127.0.0.1:3080:3080 \
  -e DSH_BIND_ADDRESS=auto \
  -e DSH_PUBLIC_URL=http://127.0.0.1:3080 \
  -e DSH_TRUSTED_HOSTS=127.0.0.1:3080 \
  -v dsh-home:/home/node/.dsh \
  -v dsh-workspace:/workspace \
  ghcr.io/expliyh/deepseek-harness-docker:latest

docker logs -f deepseek-harness
```

### 方式二：Docker Compose

将以下内容保存为默认文件名 [`docker-compose.yaml`](docker-compose.yaml) 并启动。该方式会拉取已发布的镜像，无需克隆仓库或本地构建，但需要 Compose v2。

```yaml
# Runs the published DeepSeek Harness image from GitHub Container Registry.
# Usage: docker compose -f docker-compose.yaml up -d
name: deepseek-harness-docker

services:
  deepseek-harness:
    image: ghcr.io/expliyh/deepseek-harness-docker:latest
    restart: unless-stopped
    ports:
      - "${DSH_HOST_IP:-127.0.0.1}:${DSH_PORT:-3080}:3080"
    environment:
      DSH_HOME: /home/node/.dsh
      DSH_PORT: "3080"
      DSH_BIND_ADDRESS: auto
      DSH_PUBLIC_URL: "http://${DSH_HOST_IP:-127.0.0.1}:${DSH_PORT:-3080}"
      DSH_TRUSTED_HOSTS: "${DSH_HOST_IP:-127.0.0.1}:${DSH_PORT:-3080}"
      TZ: Asia/Shanghai
    volumes:
      - dsh-home:/home/node/.dsh
      - dsh-workspace:/workspace
    security_opt:
      - no-new-privileges:true
    stop_grace_period: 30s
    healthcheck:
      test: ["CMD", "node", "/usr/local/bin/dsh-healthcheck.mjs"]
      interval: 30s
      timeout: 8s
      retries: 3
      start_period: 60s

volumes:
  dsh-home:
  dsh-workspace:
```

```sh
docker compose -f docker-compose.yaml up -d
docker compose -f docker-compose.yaml logs -f deepseek-harness
```

无论使用哪种方式，都请打开日志中输出的 `dsh web:` URL，建立浏览器会话。该 URL 含有启动凭据，请勿公开。随后在 Web UI 中打开**设置 → 模型**，添加模型提供商及其凭据。镜像中没有内置任何 API 密钥。

两种方式都设置 `DSH_BIND_ADDRESS=auto`，由入口脚本在启动时选择容器的非回环 IPv4 地址。Compose 文件根据 `DSH_HOST_IP` 和 `DSH_PORT` 生成宿主发布地址、`DSH_PUBLIC_URL` 和 `DSH_TRUSTED_HOSTS`，二者默认分别为 `127.0.0.1` 和 `3080`。更改宿主地址前请先阅读[远程访问](#远程访问)。

## 镜像内容

| 组件 | 封装选择 |
| --- | --- |
| DeepSeek Harness | `@deepseek-ai/dsh@0.3.0-rc.2`，通过 `npm ci` 按 `package-lock.json` 从 npm 安装；构建时校验 `dsh --version` |
| Node.js 基础镜像 | `node:26.13.1-bookworm-slim`，在 [`Dockerfile`](Dockerfile) 中按摘要固定 |
| 发布平台 | `linux/amd64`、`linux/arm64` |
| 运行用户 | 非特权 `node` 用户（UID/GID 1000） |
| 状态与工作区 | `/home/node/.dsh`、`/workspace`，声明为 `VOLUME` |

## 配置

| 变量 | 默认值 | 作用 |
| --- | --- | --- |
| `DSH_HOST_IP` | `127.0.0.1` | 仅用于 Compose 的插值变量。供端口发布、`DSH_PUBLIC_URL` 和 `DSH_TRUSTED_HOSTS` 使用的宿主机 IPv4 地址。 |
| `DSH_HOME` | `/home/node/.dsh` | 容器内的 DSH 状态目录。修改后，请把持久化卷挂载到新路径。 |
| `DSH_PORT` | `3080` | 容器内的监听端口。两个 Compose 文件也把它用作宿主机发布端口。 |
| `DSH_BIND_ADDRESS` | `auto` | `auto` 会选择容器第一个非回环 IPv4 地址。也可以指定一个具体地址；`0.0.0.0` 等通配地址会被拒绝。 |
| `DSH_PUBLIC_URL` | 未设置；Compose 为 `http://${DSH_HOST_IP}:${DSH_PORT}` | DSH 在启动链接中公布的浏览器访问基址，可包含路径前缀。设置它并不会授权该来源。 |
| `DSH_TRUSTED_HOSTS` | 未设置；Compose 为 `${DSH_HOST_IP}:${DSH_PORT}` | DSH 的 Host/Origin 校验允许的 authority 列表，以逗号分隔（`host` 或 `host:port`）。不带端口的 host 会匹配任意端口；条目两侧的空白会被忽略。 |
| `TZ` | 未设置；Compose 设为 `Asia/Shanghai` | 容器时区。 |

两个 Compose 文件都把 `DSH_HOST_IP` 和 `DSH_PORT` 作为宿主机侧的插值变量。例如，在与 Compose 文件同级的 `.env` 中写入：

```sh
DSH_HOST_IP=192.168.1.10
DSH_PORT=8080
```

Compose 随后会发布 `192.168.1.10:8080` 并映射到容器的 `3080` 端口，同时设置 `DSH_PUBLIC_URL=http://192.168.1.10:8080` 和 `DSH_TRUSTED_HOSTS=192.168.1.10:8080`。`DSH_HOST_IP` 必须是客户端访问宿主机时使用的具体 IPv4 地址，不能是主机名或通配地址。`DSH_HOST_IP` 设为非回环地址会把明文 HTTP 的 Web UI 发布到该网络接口，请仅在可信网络或 TLS 反向代理之后这样做。

直接运行 `docker run` 时，`DSH_PORT` 决定容器内的监听端口；更改宿主地址或端口时，需要同步更新 `-p` 映射、`-e DSH_PUBLIC_URL` 和 `-e DSH_TRUSTED_HOSTS`。

## 数据与生命周期

两个数据目录都在镜像中声明为 `VOLUME`。示例通过命名卷挂载它们，以便使用稳定的卷名；如果不显式挂载，Docker 会创建匿名卷。

- **DSH 状态 — `dsh-home` → `/home/node/.dsh`。** DSH 的 profile、设置、会话和已保存的模型凭据存放在这里。更换容器时请保留此卷；删除它会丢失这些状态。
- **Agent 工作区 — `dsh-workspace` → `/workspace`。** 这是提供给 DSH 的工作目录。如果其中保存了重要文件，请自行备份。
- **权限。** 入口脚本以 root 准备这两个目录，然后通过 `gosu` 降权到 `node`（UID/GID 1000）再启动 DSH。如果绑定挂载宿主机上已有的目录，请确保 UID/GID 1000 可以读写。
- **更新。** 拉取新镜像后，使用相同的卷重新创建容器即可。使用 `docker-compose.yaml` 时，运行 `docker compose -f docker-compose.yaml pull && docker compose -f docker-compose.yaml up -d`；使用 `compose.yaml` 进行本地源码构建时，运行 `git pull && docker compose up -d --build`。重新创建容器不会删除命名卷。`latest` 跟随 `main` 的成功构建；DSH 版本标签仅由匹配的 `v*` 发布标签生成。如果需要可预测的部署，请固定版本标签、`sha-*` 提交标签或镜像摘要。
- **健康检查。** 内置健康检查会向绑定地址的 `/` 发起请求，并把未认证时预期的 `401` 视为唯一健康响应。可以用 `docker ps` 查看状态。对于快速开始中名为 `deepseek-harness` 的容器，可运行 `docker inspect --format '{{json .State.Health}}' deepseek-harness` 和 `docker logs deepseek-harness` 检查失败详情。

## 远程访问

DSH 可以读取和修改工作区并执行命令，而且其 Web UI 默认使用明文 HTTP。不要把端口直接发布到不受信任的网络。请优先使用 SSH 隧道或 VPN，或者把 DSH 放在终止 TLS 的反向代理之后。

使用反向代理时，需要同时配置以下各项：

- 将 `DSH_PUBLIC_URL` 设为浏览器可见的基址，包含 `https://` 和所有公开路径前缀。
- 将浏览器访问的 authority 加入 `DSH_TRUSTED_HOSTS`，例如 `dsh.example.com` 或 `dsh.example.com:8443`。仅设置公开 URL 并不能通过 Host/Origin 校验。
- 保留浏览器的 `Host` 请求头，转发 WebSocket 升级请求，并在转发到容器的根路径路由之前剥离公开路径前缀。若通过路径前缀提供服务，代理还需处理 cookie 作用域和末尾斜杠；请参阅上游的[反向代理指南](https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/user/guide/public-deployments.zh.md)。
- 仅向外界暴露代理，并在代理处终止 HTTPS。启动 token 和会话 cookie 不得在不受信任的明文 HTTP 中传输。

使用 Compose 文件进行基于 IP 的直接访问时，请设置 `DSH_HOST_IP`。若使用主机名或反向代理，请让发布端口继续监听回环地址，并把 Compose 文件或 Compose override 中的 `DSH_PUBLIC_URL` 和 `DSH_TRUSTED_HOSTS` 修改或覆盖为浏览器可见的 URL 和 authority，然后重新创建容器。

## 运行方式

容器的默认命令是 `web`。入口脚本会将它展开为 `dsh --profile web --no-open`，并附加具体的绑定主机、`DSH_PORT`，以及可选的 `--public-url` 和 `--trusted-host` 参数。`web` 之后的其他参数会原样传入。Tini 以 PID 1 运行，入口脚本通过 `gosu` 降权，DSH 进程以 `node` 用户运行。

DSH 有意拒绝通配地址监听。默认的 `DSH_BIND_ADDRESS=auto` 会在启动时解析出容器的非回环 IPv4 地址，因此进程可以在容器内监听，同时由 Docker 把端口发布到配置的宿主地址（默认 `127.0.0.1`）。

### Linux 沙箱

DSH 默认权限模式会把 shell 工具限制在工作区内。本镜像安装了 `bubblewrap`；当容器内基于命名空间的 `bwrap` 不可用时，DSH 会回退到内置的 Landlock 启动器。Landlock 依赖宿主内核，因此请在启用 Landlock 的内核上运行。如果两个后端都不可用，受限命令会以 `SANDBOX_UNAVAILABLE` 失败，而不是不加限制地执行；`danger-full-access` 权限预设会绕过沙箱。构建工作流会在构建出的镜像内探测沙箱后端。

## 构建与维护

如需在本地从源码构建，请使用仓库自带的 [`compose.yaml`](compose.yaml)。它会从源码构建 `deepseek-harness-docker:local`：

```sh
git clone https://github.com/expliyh/deepseek-harness-docker.git
cd deepseek-harness-docker
docker compose up -d --build
```

[构建工作流](.github/workflows/build.yml)会在向 `main` 推送、推送匹配的 `v*` 发布标签、手动触发以及创建拉取请求时运行。它会构建 amd64 镜像、启动冒烟测试容器、等待带认证凭据的 `dsh web:` 启动 URL，要求未认证的根路径请求返回 `401`，运行内置健康检查，并验证至少有一个可用的 Linux 沙箱后端。拉取请求只执行校验；其他运行随后会构建多架构镜像并推送到 `ghcr.io/expliyh/deepseek-harness-docker`。

向 `main` 的成功推送会发布 `latest` 和 `sha-<commit>`。`v*` 发布标签的名称必须等于 `v<DSH 版本>`，并会发布 DSH 版本标签和 `sha-<commit>`。手动触发会根据所选 ref 以相同规则发布。工作流仅使用作用于当次运行的 `GITHUB_TOKEN`，仓库中没有保存镜像仓库凭据。[Dependabot](.github/dependabot.yml) 每周检查 Docker 基础镜像、npm 依赖和 GitHub Actions，并为更新创建拉取请求。

## 问题与贡献

如果遇到封装或文档问题，请在本仓库提交 issue 或 pull request。DSH 本身的问题请提交到[上游仓库](https://github.com/deepseek-ai/deepseek-harness)。请勿在 issue 中附带启动 URL、API 密钥或私有会话数据。

## 许可

本仓库的封装代码采用 [`AGPL-3.0-only`](LICENSE) 许可。DeepSeek Harness 由 DeepSeek 开发，另行采用 MIT 许可证；其声明保留在 [`licenses/DEEPSEEK-HARNESS-MIT.txt`](licenses/DEEPSEEK-HARNESS-MIT.txt)。Node.js、Debian 软件包和 npm 依赖各自保留其许可证。详情见 [`NOTICE.md`](NOTICE.md)。
