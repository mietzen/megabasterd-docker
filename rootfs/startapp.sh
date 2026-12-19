#!/bin/sh

# Unlock/create an empty-password login keyring so MB2's libsecret credential
# store works headless (best effort; printf, not echo -n: dash's echo has no -n)
printf '' | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1 || true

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
