FROM node:26.13.1-bookworm-slim@sha256:0042e17d232a87a2cd485be1da7900fca4d10a4ad11b29e9285da1d2e54798c9

LABEL org.opencontainers.image.title="DeepSeek Harness Docker" \
      org.opencontainers.image.description="Container runtime for the official @deepseek-ai/dsh npm package" \
      org.opencontainers.image.licenses="AGPL-3.0-only"

RUN apt-get update \
    && apt-get install -y --no-install-recommends bubblewrap ca-certificates git gosu procps tini \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /opt/dsh

COPY package.json package-lock.json ./

RUN DSH_VERSION="$(node -p "require('./package.json').dependencies['@deepseek-ai/dsh']")" \
    && npm ci --omit=dev --no-audit --no-fund \
    && test "$(node_modules/.bin/dsh --version)" = "${DSH_VERSION}" \
    && npm cache clean --force

ENV NODE_ENV=production \
    PATH="/opt/dsh/node_modules/.bin:${PATH}" \
    DSH_HOME=/home/node/.dsh \
    DSH_PORT=3080 \
    DSH_BIND_ADDRESS=auto

RUN mkdir -p "${DSH_HOME}" /workspace \
    && chown -R node:node "${DSH_HOME}" /workspace

VOLUME ["/home/node/.dsh", "/workspace"]

COPY docker-entrypoint.sh /usr/local/bin/docker-entrypoint.sh
COPY healthcheck.mjs /usr/local/bin/dsh-healthcheck.mjs

RUN chmod 0755 /usr/local/bin/docker-entrypoint.sh \
    && chmod 0644 /usr/local/bin/dsh-healthcheck.mjs

# Keep the packaging license and upstream notice with the distributed image.
COPY LICENSE NOTICE.md /usr/share/doc/deepseek-harness-docker/
COPY licenses/DEEPSEEK-HARNESS-MIT.txt /usr/share/doc/deepseek-harness-docker/licenses/

WORKDIR /workspace
EXPOSE 3080

HEALTHCHECK --interval=30s --timeout=8s --start-period=60s --retries=3 \
    CMD ["node", "/usr/local/bin/dsh-healthcheck.mjs"]

ENTRYPOINT ["/usr/bin/tini", "--", "/usr/local/bin/docker-entrypoint.sh"]
CMD ["web"]
