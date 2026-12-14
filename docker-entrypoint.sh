#!/bin/sh
set -eu

# Prepare the two writable mounts as root, then run both the launcher and DSH
# as the unprivileged node user (UID/GID 1000 in the official Node image).
if [ "$(id -u)" = "0" ]; then
    mkdir -p "${DSH_HOME}" /workspace
    chown -R node:node "${DSH_HOME}"
    chown node:node /workspace
    exec gosu node "$0" "$@"
fi

# "web" is the supported container entrypoint. Any additional arguments are
# appended to the web profile arguments below.
if [ "${1:-}" != "web" ]; then
    exec dsh "$@"
fi
shift

bind_address="${DSH_BIND_ADDRESS:-auto}"
if [ "${bind_address}" = "auto" ]; then
    # DSH intentionally rejects wildcard listeners. Resolve the container's
    # concrete non-loopback IPv4 address at startup instead.
    bind_address="$(node -e 'const os=require("node:os");const rows=Object.values(os.networkInterfaces()).flat();const hit=rows.find((r)=>r&&r.family==="IPv4"&&!r.internal);if(hit)process.stdout.write(hit.address);')"
fi

case "${bind_address}" in
    ""|"0.0.0.0"|"::"|"[::]")
        echo "dsh-entrypoint: no concrete non-wildcard bind address is available" >&2
        exit 2
        ;;
esac

set -- --profile web --no-open --host "${bind_address}" --port "${DSH_PORT:-3080}" "$@"

if [ -n "${DSH_PUBLIC_URL:-}" ]; then
    set -- "$@" --public-url "${DSH_PUBLIC_URL}"
fi

if [ -n "${DSH_TRUSTED_HOSTS:-}" ]; then
    old_ifs="${IFS}"
    set -f
    IFS=,
    for authority in ${DSH_TRUSTED_HOSTS}; do
        authority="$(printf '%s' "${authority}" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
        if [ -n "${authority}" ]; then
            set -- "$@" --trusted-host "${authority}"
        fi
    done
    IFS="${old_ifs}"
    set +f
fi

exec dsh "$@"
