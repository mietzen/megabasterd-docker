#!/bin/sh

# Unlock/create the login keyring so MB2's libsecret credential store works
# headless (issue #86: piping an EMPTY password leaves the keyring
# uninitialized - gnome-keyring treats zero-length input as "no password",
# and MegaDoctor then fails with "Could not save the accounts").
# Password source, in order:
#   1. /run/secrets/keyring_password (operator-supplied docker secret)
#   2. /config/.keyring-password (generated on first start, 0600, persisted
#      in the /config volume so it survives restarts/recreation/upgrades)
kr_pw_file=/config/.keyring-password
if [ -r /run/secrets/keyring_password ]; then
    kr_pw=$(cat /run/secrets/keyring_password)
elif [ -s "$kr_pw_file" ]; then
    kr_pw=$(cat "$kr_pw_file")
else
    umask 077
    kr_pw=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
    printf '%s' "$kr_pw" > "$kr_pw_file"
    echo "generated new keyring password at $kr_pw_file" >&2
fi
if printf '%s' "$kr_pw" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1; then
    :
else
    echo "WARNING: could not unlock/create the login keyring (wrong password in $kr_pw_file or /run/secrets/keyring_password?); credential store may not work" >&2
fi
gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1 || true
unset kr_pw

# Clear stale locks from a previous container instance (otherwise the app
# exits immediately); upstream's own docker setup does the same.
# The jlesage base sets XDG_DATA_HOME=/config/xdg/data, so the real profile is
# NOT under $HOME/.local/share.
profile="${XDG_DATA_HOME:-$HOME/.local/share}/MegaBasterd/MegaBasterd 2"
rm -f -- "$profile/desktop.lock" "$profile/smartproxy.sqlite3.lock" "$profile/transfer-history.sqlite3.lock" 2>/dev/null || true

# Default downloads to /output: Qt reads XDG_DOWNLOAD_DIR from
# $XDG_CONFIG_HOME/user-dirs.dirs, and the jlesage base points
# XDG_CONFIG_HOME at /config/xdg/config (not /config/.config).
# Write only when missing so a user-changed download dir survives restarts.
xdg_config="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$xdg_config"
if [ -w /output ] && [ ! -e "$xdg_config/user-dirs.dirs" ]; then
    echo 'XDG_DOWNLOAD_DIR="/output"' > "$xdg_config/user-dirs.dirs"
fi

cd /config
exec /opt/app/bin/megabasterd2
