# DeepSeek Harness Docker

**English** | [简体中文](README.zh-CN.md)

An independent container image for [DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness) (`@deepseek-ai/dsh`). It runs the official npm package as a self-hosted Web UI with persistent state on `linux/amd64` and `linux/arm64`.

This repository contains the container packaging only. It does not vendor, fork, or patch DSH, and it is not an official DeepSeek distribution. DSH is developer-preview software; read its [security notes](https://github.com/deepseek-ai/deepseek-harness/blob/master/SAFETY.md) before exposing it to other users.

## Quick start

Choose one of the following methods. Both default to publishing the Web UI on host loopback, keep data in persistent volumes, and use the same post-start setup.

### Option 1: docker run

Run the published image directly:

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

### Option 2: Docker Compose

Save the following as the default filename, [`docker-compose.yaml`](docker-compose.yaml), and start it. This pulls the published image; no clone or local build is needed. Compose v2 is required.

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

After either method, open the `dsh web:` URL printed in the logs to establish a browser session. The URL contains a launch credential; keep it private. Then open **Settings → Models** in the Web UI and add a provider and its credentials. No API key is built into the image.

Both methods set `DSH_BIND_ADDRESS=auto`, letting the entrypoint select the container's non-loopback IPv4 address at startup. The Compose files derive the published host address, `DSH_PUBLIC_URL`, and `DSH_TRUSTED_HOSTS` from `DSH_HOST_IP` and `DSH_PORT`, which default to `127.0.0.1` and `3080`. See [Remote access](#remote-access) before changing the host address.

## What is included

| Component | Packaging choice |
| --- | --- |
| DeepSeek Harness | `@deepseek-ai/dsh@0.3.0-rc.2`, installed from npm with `npm ci` using `package-lock.json`; the build checks `dsh --version` |
| Node.js base | `node:26.13.1-bookworm-slim`, pinned by digest in [`Dockerfile`](Dockerfile) |
| Published platforms | `linux/amd64`, `linux/arm64` |
| Runtime user | Unprivileged `node` user (UID/GID 1000) |
| State and workspace | `/home/node/.dsh` and `/workspace`, declared as `VOLUME` |

## Configuration

| Variable | Default | Purpose |
| --- | --- | --- |
| `DSH_HOST_IP` | `127.0.0.1` | Compose-only interpolation variable. Host IPv4 address used for the published port and for `DSH_PUBLIC_URL` and `DSH_TRUSTED_HOSTS`. |
| `DSH_HOME` | `/home/node/.dsh` | DSH state directory inside the container. If you change it, mount the persistent volume at the new path. |
| `DSH_PORT` | `3080` | Listener port inside the container. Both Compose files also use it as the published host port. |
| `DSH_BIND_ADDRESS` | `auto` | `auto` selects the container's first non-loopback IPv4 address. You can set one concrete address instead; wildcard addresses such as `0.0.0.0` are rejected. |
| `DSH_PUBLIC_URL` | Unset; Compose: `http://${DSH_HOST_IP}:${DSH_PORT}` | Browser-facing base URL DSH advertises in its startup link. It may include a path prefix. Setting it does not authorize that origin. |
| `DSH_TRUSTED_HOSTS` | Unset; Compose: `${DSH_HOST_IP}:${DSH_PORT}` | Comma-separated authorities (`host` or `host:port`) admitted by DSH's Host/Origin check. A host without a port matches any port; whitespace around entries is ignored. |
| `TZ` | Unset; Compose sets `Asia/Shanghai` | Container timezone. |

Both Compose files expose `DSH_HOST_IP` and `DSH_PORT` as host-side interpolation variables. For example, put the following in a `.env` file next to the Compose file:

```sh
DSH_HOST_IP=192.168.1.10
DSH_PORT=8080
```

Compose then publishes `192.168.1.10:8080`, maps it to container port `3080`, and sets `DSH_PUBLIC_URL=http://192.168.1.10:8080` and `DSH_TRUSTED_HOSTS=192.168.1.10:8080`. `DSH_HOST_IP` must be a concrete IPv4 address that clients use to reach the host, not a hostname or wildcard address. Binding to a non-loopback address exposes the plain-HTTP Web UI on that interface, so do this only on a trusted network or behind a TLS proxy.

For a plain `docker run`, `DSH_PORT` selects the in-container listener port; when you change the host address or port, update the `-p` mapping, `-e DSH_PUBLIC_URL`, and `-e DSH_TRUSTED_HOSTS` together.

## Data and lifecycle

Both data directories are declared as `VOLUME` in the image. The examples mount named volumes over them so the data has stable names; without an explicit mount, Docker creates anonymous volumes.

- **DSH state — `dsh-home` → `/home/node/.dsh`.** Profiles, settings, sessions, and saved model credentials live here. Keep this volume across container replacements; removing it discards that state.
- **Agent workspace — `dsh-workspace` → `/workspace`.** This is the working directory presented to DSH. Back it up if it holds important files.
- **Permissions.** The entrypoint prepares both directories as root and then drops to `node` (UID/GID 1000) before starting DSH. If you bind-mount existing host directories, make sure UID/GID 1000 can read and write them.
- **Updates.** Pull a newer image, then recreate the container with the same volumes. With `docker-compose.yaml`, run `docker compose -f docker-compose.yaml pull && docker compose -f docker-compose.yaml up -d`. For a local source build with `compose.yaml`, run `git pull && docker compose up -d --build`. Named volumes survive container recreation. `latest` follows successful builds from `main`; the DSH version tag is published only by matching `v*` release tags. Pin a version tag, a `sha-*` commit tag, or an image digest for predictable deployments.
- **Health.** The built-in healthcheck requests `/` on the bound address and treats only `401` (the expected unauthenticated response) as healthy. Use `docker ps` to check status. For the container named `deepseek-harness` in the quick start, inspect failures with `docker inspect --format '{{json .State.Health}}' deepseek-harness` and `docker logs deepseek-harness`.

## Remote access

DSH can read and modify its workspace and run commands, and its Web UI uses plain HTTP by default. Do not publish its port directly to an untrusted network. Prefer an SSH tunnel or VPN, or place DSH behind a TLS-terminating reverse proxy.

For a reverse proxy, configure all of the following:

- Set `DSH_PUBLIC_URL` to the browser-visible base URL, including `https://` and any public path prefix.
- Add the browser-visible authority to `DSH_TRUSTED_HOSTS`, for example `dsh.example.com` or `dsh.example.com:8443`. The public URL alone does not grant access through the Host/Origin check.
- Preserve the browser's `Host` header, forward WebSocket upgrades, and strip any public path prefix before forwarding to the container's origin-root routes. Serving under a path prefix also requires the proxy to handle cookie scope and the trailing slash; see the upstream [reverse-proxy guide](https://github.com/deepseek-ai/deepseek-harness/blob/master/docs/user/guide/public-deployments.md).
- Expose only the proxy to the outside world, and terminate HTTPS there. The startup token and session cookie must not travel over untrusted plain HTTP.

With a Compose file, set `DSH_HOST_IP` for direct IP-based access. For a hostname or reverse proxy, keep the published port on loopback and change or override `DSH_PUBLIC_URL` and `DSH_TRUSTED_HOSTS` in the Compose file or a Compose override, then recreate the container.

## How it runs

The container's default command is `web`, which the entrypoint expands to `dsh --profile web --no-open` with a concrete host, `DSH_PORT`, and the optional `--public-url` and `--trusted-host` flags. Extra arguments after `web` are passed through. Tini runs as PID 1, the entrypoint drops privileges with `gosu`, and the DSH process runs as `node`.

DSH intentionally refuses wildcard listeners. The default `DSH_BIND_ADDRESS=auto` resolves the container's non-loopback IPv4 address at startup, so the process can listen inside the container while Docker publishes the port on the configured host address (`127.0.0.1` by default).

### Linux sandbox

The default DSH permission mode confines shell tools to the workspace. This image installs `bubblewrap`; when namespace-based `bwrap` is unavailable inside the container, DSH falls back to its built-in Landlock launcher. Landlock depends on the host kernel, so run on a kernel with Landlock enabled. If neither backend is usable, confined commands fail with `SANDBOX_UNAVAILABLE` instead of running unconfined; the `danger-full-access` permission preset bypasses confinement. The build workflow probes the sandbox backends inside the built image.

## Image builds and maintenance

To build locally from a checkout, use the bundled [`compose.yaml`](compose.yaml). It builds `deepseek-harness-docker:local` from source:

```sh
git clone https://github.com/expliyh/deepseek-harness-docker.git
cd deepseek-harness-docker
docker compose up -d --build
```

The [build workflow](.github/workflows/build.yml) runs on pushes to `main`, matching `v*` release tags, manual dispatches, and pull requests. It builds an amd64 image, starts a smoke container, waits for the authenticated `dsh web:` launch URL, requires the unauthenticated root request to return `401`, runs the built-in healthcheck, and verifies that a Linux sandbox backend is usable. Pull requests stop after verification; other runs then build and push the multi-architecture image to `ghcr.io/expliyh/deepseek-harness-docker`.

Successful pushes to `main` publish `latest` and `sha-<commit>`. A `v*` release tag must equal `v<DSH version>` and publishes the DSH version tag and `sha-<commit>`. Manual dispatches follow the selected ref in the same way. The workflow uses the run-scoped `GITHUB_TOKEN`; no registry secret is stored in this repository. [Dependabot](.github/dependabot.yml) checks the Docker base image, npm dependencies, and GitHub Actions weekly and opens pull requests for updates.

## Issues and contributions

Open an issue or pull request here for packaging or documentation problems. Report bugs in DSH itself to the [upstream repository](https://github.com/deepseek-ai/deepseek-harness). Never include launch URLs, API keys, or private session data in an issue.

## License

The packaging in this repository is licensed under [`AGPL-3.0-only`](LICENSE). DeepSeek Harness is developed by DeepSeek and licensed separately under the MIT License; its notice is preserved in [`licenses/DEEPSEEK-HARNESS-MIT.txt`](licenses/DEEPSEEK-HARNESS-MIT.txt). Node.js, Debian packages, and npm dependencies retain their own licenses. See [`NOTICE.md`](NOTICE.md) for details.
