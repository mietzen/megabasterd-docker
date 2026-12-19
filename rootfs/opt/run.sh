#!/bin/bash
# Main runtime, runs as user mb2 with HOME=/config (the profile volume).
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

# Web login password (KasmVNC HTTP Basic auth, user "mb2" -> browser login
# dialog; the noVNC UI has no in-page password field). Stored without a
# trailing newline so copy-paste from the file cannot break the login.
if [[ -z ${WEB_PASSWORD:-} ]]; then
    if [[ ! -s /config/web_password ]]; then
        openssl rand -hex 16 | tr -d '\n' > /config/web_password
        chmod 600 /config/web_password
    fi
    WEB_PASSWORD=$(cat /config/web_password)
fi
[[ ${#WEB_PASSWORD} -ge 16 && "$WEB_PASSWORD" != *$'\n'* ]] || { echo "Invalid WEB_PASSWORD (need >= 16 chars, single line)" >&2; exit 1; }
printf '%s\n%s\n' "$WEB_PASSWORD" "$WEB_PASSWORD" | kasmvncpasswd -u mb2 -wo "$XDG_RUNTIME_DIR/passwd"
unset WEB_PASSWORD

# gnome-keyring unlock password (credential store for MB2 accounts)
if [[ -z ${KEYRING_PASSWORD:-} ]]; then
    if [[ ! -s /config/keyring_password ]]; then
        openssl rand -hex 32 > /config/keyring_password
        chmod 600 /config/keyring_password
    fi
    KEYRING_PASSWORD=$(cat /config/keyring_password)
fi
[[ ${#KEYRING_PASSWORD} -ge 16 ]] || { echo "Invalid KEYRING_PASSWORD (need >= 16 chars)" >&2; exit 1; }
printf '%s' "$KEYRING_PASSWORD" | gnome-keyring-daemon --unlock --components=secrets --control-directory="$XDG_RUNTIME_DIR/keyring" >/dev/null
gnome-keyring-daemon --start --components=secrets --control-directory="$XDG_RUNTIME_DIR/keyring" >/dev/null
unset KEYRING_PASSWORD

# VNC server + web UI on port 5800 (what caddy/healthcheck already point at)
Xvnc :1 -interface 0.0.0.0 -publicIP 127.0.0.1 -geometry 1440x900 -depth 24 \
  -websocketPort 5800 -httpd /usr/share/kasmvnc/www -SecurityTypes None \
  -KasmPasswordFile "$XDG_RUNTIME_DIR/passwd" -nolisten tcp &
server=$!
for i in {1..100}; do
    kill -0 "$server" 2>/dev/null || break
    xdpyinfo >/dev/null 2>&1 && break
    sleep .1
done
xdpyinfo >/dev/null

openbox --config-file /etc/mb2.xml &
for i in {1..100}; do
    xprop -root _NET_SUPPORTING_WM_CHECK 2>/dev/null | grep -q 'window id' && break
    sleep .1
done

/opt/app/bin/megabasterd2 &
app=$!
trap 'kill -TERM "$app" 2>/dev/null || true; wait "$app" 2>/dev/null || true; exit 0' TERM INT
wait -n "$server" "$app"
