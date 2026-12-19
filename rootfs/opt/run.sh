#!/bin/bash
# Main runtime, runs as user mb2 with HOME=/config (the profile volume).
# Stack: Xvnc (no auth) + openbox + megabasterd2 + websockify serving noVNC
# on port 5800 - same UX as the old jlesage/baseimage-gui image.
set -euo pipefail
umask 077
export HOME=/config
export XDG_RUNTIME_DIR=/tmp/mb2
mkdir -p "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"

# Default downloads go to the /output volume
mkdir -p "$HOME/.config"
if [[ -w /output ]]; then
    echo 'XDG_DOWNLOAD_DIR="/output"' > "$HOME/.config/user-dirs.dirs"
fi

# One-time export of a legacy Java MegaBasterd profile (if present)
/opt/migrate-legacy.sh || true

# gnome-keyring unlock password (credential store for MB2 accounts)
if [[ -z ${KEYRING_PASSWORD:-} ]]; then
    if [[ ! -s /config/keyring_password ]]; then
        openssl rand -hex 32 | tr -d '\n' > /config/keyring_password
        chmod 600 /config/keyring_password
    fi
    KEYRING_PASSWORD=$(cat /config/keyring_password)
fi
[[ ${#KEYRING_PASSWORD} -ge 16 ]] || { echo "Invalid KEYRING_PASSWORD (need >= 16 chars)" >&2; exit 1; }
printf '%s' "$KEYRING_PASSWORD" | gnome-keyring-daemon --unlock --components=secrets --control-directory="$XDG_RUNTIME_DIR/keyring" >/dev/null
gnome-keyring-daemon --start --components=secrets --control-directory="$XDG_RUNTIME_DIR/keyring" >/dev/null
unset KEYRING_PASSWORD

# X server (VNC auth disabled, localhost only - websockify is the only client)
Xvnc :1 -geometry 1440x900 -depth 24 -SecurityTypes None -rfbport 5900 -localhost &
server=$!
for i in {1..100}; do
    kill -0 "$server" 2>/dev/null || break
    xdpyinfo >/dev/null 2>&1 && break
    sleep .1
done
xdpyinfo >/dev/null

openbox &
for i in {1..100}; do
    xprop -root _NET_SUPPORTING_WM_CHECK 2>/dev/null | grep -q 'window id' && break
    sleep .1
done

# noVNC web UI + websocket proxy on port 5800 (what caddy/healthcheck point at)
websockify --web /usr/share/novnc 5800 localhost:5900 &
web=$!

# Remove stale locks from a previous container instance (upstream does the
# same; a leftover desktop.lock makes the app exit immediately)
profile="$HOME/.local/share/MegaBasterd/MegaBasterd 2"
rm -f -- "$profile/desktop.lock" "$profile/smartproxy.sqlite3.lock" "$profile/transfer-history.sqlite3.lock"

/opt/app/bin/megabasterd2 &
app=$!
trap 'kill -TERM "$app" 2>/dev/null || true; wait "$app" 2>/dev/null || true; exit 0' TERM INT
wait -n "$server" "$web" "$app"
