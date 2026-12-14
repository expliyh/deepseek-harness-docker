# DeepSeek Harness Docker

An independent, reproducible container image for
[DeepSeek Harness](https://github.com/deepseek-ai/deepseek-harness)
(`@deepseek-ai/dsh`). This repository contains only the container packaging;
it does not vendor or modify DSH.

> Local status: this repository was initialized locally. No GitHub remote was
> created and no GitHub Actions run was triggered.

## Pinned components

| Component | Pin |
| --- | --- |
| DSH | `@deepseek-ai/dsh@0.3.0-rc.2` via `package-lock.json` |
| Node.js base | `node:26.13.1-bookworm-slim` with its index digest in `Dockerfile` |
| Packaging license | `AGPL-3.0-only` |
| Architectures | `linux/amd64`, `linux/arm64` |

DSH is developer-preview software. See the upstream
[security notes](https://github.com/deepseek-ai/deepseek-harness/blob/master/SAFETY.zh.md).

## Design

- Runs `dsh --profile web --no-open` using the pinned npm package.
- DSH refuses wildcard binds such as `0.0.0.0`. When `DSH_BIND_ADDRESS=auto`,
  the entrypoint selects the container's concrete non-loopback IPv4 address at
  startup. Use `DSH_PUBLIC_URL` for the browser-visible base URL and
  `DSH_TRUSTED_HOSTS` (comma-separated authorities) for the Host/Origin fence.
- The entrypoint prepares the two writable mounts as root, then drops to the
  unprivileged `node` user through `gosu` before launching DSH.
- Persistent state lives in `/home/node/.dsh`; the dedicated agent workspace is
  `/workspace`.
- No API key is baked into the image or Compose file. After first login, enter
  the provider credential in the Web UI under **Settings → Models**.
- The container healthcheck requests the bound root and accepts the expected
  unauthenticated `401` as proof that the Web listener is alive.

## Environment variables

| Variable | Default | Purpose |
| --- | --- | --- |
| `DSH_HOME` | `/home/node/.dsh` | Persistent DSH configuration and session state |
| `DSH_PORT` | `3080` | Listener port inside the container |
| `DSH_BIND_ADDRESS` | `auto` | `auto` chooses the container IPv4; or set one concrete local address |
| `DSH_PUBLIC_URL` | unset | Browser-visible base URL printed in the startup link |
| `DSH_TRUSTED_HOSTS` | unset | Comma-separated browser authorities accepted by DSH |

## Local build

```sh
docker compose up -d --build
docker compose ps
docker compose logs deepseek-harness
```

The startup log contains a `dsh web:` link with a process credential. Treat
that link as a secret. Log in and then configure a model API key in the UI.

The default Compose file binds the published port to `127.0.0.1` only. For
access from another machine, use an SSH tunnel, a VPN, or a TLS reverse proxy;
do not expose plain HTTP or the startup token to an untrusted network.

## GitHub Actions and GHCR publication

When pushed to GitHub, [`build.yml`](.github/workflows/build.yml) is designed
to:

1. Build the amd64 image and verify `dsh --version` during the Docker build.
2. Start a smoke container, wait for `dsh web:`, and require an unauthenticated
   response of `401`.
3. Build and push `linux/amd64` and `linux/arm64` images to
   `ghcr.io/<owner>/<repository>`.
4. Push the release-version and commit-SHA tags plus the moving `latest` tag on
   every successful publish run, including default-branch pushes, version tags
   and manual dispatches. A concurrency group keeps an older run from
   finishing after a newer run and overwriting `latest`.

The workflow uses only the run-scoped `GITHUB_TOKEN`; no registry credential
is stored in this repository. The workflow is included for future use and was
not executed as part of the local-only setup.

## Dependabot

[`dependabot.yml`](.github/dependabot.yml) configures weekly version-update
checks on Monday in the `Asia/Shanghai` timezone for:

- **Docker**: the pinned Node.js base image in `Dockerfile`.
- **npm**: `@deepseek-ai/dsh` and its locked dependencies.
- **GitHub Actions**: action versions used by the build workflow.

Minor and patch updates are grouped per ecosystem; major updates are proposed
separately so they can be reviewed individually. npm uses the `increase`
versioning strategy so an update can raise the exact DSH pin in `package.json`
and refresh `package-lock.json`. Dependabot opens pull requests only; it does
not merge changes or deploy to the NAS.

Version-update configuration takes effect only after this repository is pushed
to GitHub and Dependabot is enabled for it. Dependabot alerts and security
updates are GitHub repository settings rather than YAML options and were not
changed by this local-only setup.
