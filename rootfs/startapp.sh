#!/bin/sh

# Unlock/create the login keyring so MB2's libsecret credential store works
# headless (issue #86: piping an EMPTY password leaves the keyring
# uninitialized - gnome-keyring treats zero-length input as "no password",
# and MegaDoctor then fails with "Could not save the accounts").
# Password source, in order:
#   1. /run/secrets/keyring_password (operator-supplied docker secret; must be
#      non-empty, otherwise it is ignored and reported)
#   2. /config/.keyring-password (generated on first start, 0600, persisted
#      in the /config volume so it survives restarts/recreation/upgrades)
kr_pw_file=/config/.keyring-password
kr_dir="${XDG_DATA_HOME:-$HOME/.local/share}/keyrings"
kr_pw=""
if [ -e /run/secrets/keyring_password ] && [ ! -r /run/secrets/keyring_password ]; then
    echo "WARNING: /run/secrets/keyring_password exists but is not readable; ignoring it" >&2
elif [ -r /run/secrets/keyring_password ] && [ -s /run/secrets/keyring_password ]; then
    kr_pw=$(cat /run/secrets/keyring_password)
    [ -n "$kr_pw" ] || echo "WARNING: /run/secrets/keyring_password is whitespace-only; ignoring it" >&2
elif [ -r /run/secrets/keyring_password ]; then
    echo "WARNING: /run/secrets/keyring_password is empty; ignoring it" >&2
fi
if [ -z "$kr_pw" ] && [ -s "$kr_pw_file" ]; then
    kr_pw=$(cat "$kr_pw_file")
    [ -n "$kr_pw" ] || echo "WARNING: $kr_pw_file is whitespace-only; treating as missing" >&2
elif [ -z "$kr_pw" ] && [ -e "$kr_pw_file" ]; then
    echo "WARNING: $kr_pw_file exists but is empty; treating as missing" >&2
fi
if [ -z "$kr_pw" ]; then
    if [ -e "$kr_dir/login.keyring" ]; then
        # Never invent a password that cannot unlock an existing keyring.
        echo "WARNING: keyring exists at $kr_dir/login.keyring but no usable password source (/run/secrets/keyring_password or $kr_pw_file); credential store stays locked. Restore the matching password file, or delete login.keyring/user.keystore and re-enter accounts in MegaDoctor." >&2
    else
        kr_pw=$(od -An -N32 -tx1 /dev/urandom | tr -d ' \n')
        # atomic, exclusive, private write; subshell so umask/set -C do not leak into the app
        kr_tmp="$kr_pw_file.tmp.$$"
        if ( set -C; umask 077; printf '%s' "$kr_pw" > "$kr_tmp" ) && chmod 600 "$kr_tmp" && mv -f "$kr_tmp" "$kr_pw_file"; then
            echo "generated new keyring password at $kr_pw_file" >&2
        else
            echo "WARNING: could not persist keyring password to $kr_pw_file (disk full?); credential store may not survive restart" >&2
            rm -f "$kr_tmp"
        fi
        unset kr_tmp
    fi
fi
if [ -n "$kr_pw" ]; then
    # NOTE: --unlock exits 0 even for wrong/empty passwords, so verify via D-Bus below.
    printf '%s' "$kr_pw" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1 || true
fi
gnome-keyring-daemon --start --components=secrets >/dev/null 2>&1 || true
unset kr_pw

# Verify the default collection actually exists and is unlocked; --unlock's exit
# code alone proves nothing (it is 0 even for wrong/empty passwords).
if command -v dbus-send >/dev/null 2>&1; then
    kr_alias=$(dbus-send --session --print-reply --dest=org.freedesktop.secrets /org/freedesktop/secrets org.freedesktop.Secret.Service.ReadAlias string:default 2>/dev/null | sed -n 's/.*object path "\(.*\)".*/\1/p')
    if [ -z "$kr_alias" ] || [ "$kr_alias" = "/" ]; then
        echo "WARNING: no default keyring collection (keyring not created, or empty password used); MB2 credential store will NOT work" >&2
    else
        kr_locked=$(dbus-send --session --print-reply --dest=org.freedesktop.secrets "$kr_alias" org.freedesktop.DBus.Properties.Get string:org.freedesktop.Secret.Collection string:Locked 2>/dev/null | sed -n 's/.*boolean \([a-z]*\).*/\1/p')
        if [ "$kr_locked" != "false" ]; then
            echo "WARNING: default keyring collection $kr_alias is locked (wrong keyring password in /run/secrets/keyring_password or $kr_pw_file?); MB2 credential store will NOT work. See recovery note in README." >&2
        fi
    fi
    unset kr_alias kr_locked
else
    echo "WARNING: dbus-send not available; could not verify keyring state" >&2
fi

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
