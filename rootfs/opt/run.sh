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

# VNC session password (classic VncAuth -> in-page password prompt in noVNC,
# no browser Basic-auth dialog). VNC auth only uses the first 8 chars.
if [[ -z ${VNC_PASSWORD:-} ]]; then
    if [[ ! -s /config/vnc_password ]]; then
        openssl rand -hex 4 | tr -d '\n' > /config/vnc_password
        chmod 600 /config/vnc_password
    fi
    VNC_PASSWORD=$(cat /config/vnc_password)
fi
[[ ${#VNC_PASSWORD} -ge 8 ]] || { echo "Invalid VNC_PASSWORD (need >= 8 chars; only first 8 are used by VNC auth)" >&2; exit 1; }
# classic VNC password file = DES(bitrev(pw8), fixed bytes), via openssl (legacy provider)
pw8=$(printf '%s' "$VNC_PASSWORD" | cut -c1-8)
hex=""
for ((i=0; i<8; i++)); do
    c="${pw8:$i:1}"
    v=$(printf '%d' "'$c")
    r=0
    for ((b=0; b<8; b++)); do r=$(( r | ((v >> b) & 1) << (7 - b) )); done
    hex+=$(printf '%02x' "$r")
done
printf '\x17\x52\x6b\x06\x23\x68\x74\x03' | openssl enc -des-ecb -K "$hex" -nosalt -nopad -provider legacy -provider default > "$XDG_RUNTIME_DIR/vncpasswd"
chmod 600 "$XDG_RUNTIME_DIR/vncpasswd"
unset VNC_PASSWORD pw8 hex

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

# VNC server + web UI on port 5800 (what caddy/healthcheck already point at).
# Web UI is served without HTTP auth; the VNC session itself requires the password.
Xvnc :1 -interface 0.0.0.0 -publicIP 127.0.0.1 -geometry 1440x900 -depth 24 \
  -websocketPort 5800 -httpd /usr/share/kasmvnc/www -SecurityTypes VncAuth \
  -rfbauth "$XDG_RUNTIME_DIR/vncpasswd" -DisableBasicAuth 1 -nolisten tcp &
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
