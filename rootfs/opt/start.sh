#!/bin/bash
# Entrypoint, runs as root: maps the container user to host-provided ids
# (USER_ID/GROUP_ID, e.g. from the NAS quadlet) and drops privileges.
set -euo pipefail
umask 077

if [[ -n ${USER_ID:-} && -n ${GROUP_ID:-} ]]; then
    groupmod -g "$GROUP_ID" mb2 2>/dev/null || true
    usermod -u "$USER_ID" -g "$GROUP_ID" mb2
    chown -R mb2:mb2 /config /output
fi
mkdir -p /config /output
chown mb2:mb2 /config /output

exec setpriv --reuid=mb2 --regid=mb2 --init-groups env HOME=/config /opt/run.sh
