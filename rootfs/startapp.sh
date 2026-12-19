#!/bin/sh

# Unlock/create an empty-password login keyring so MB2's libsecret credential
# store works headless (best effort)
echo -n "" | gnome-keyring-daemon --unlock --components=secrets >/dev/null 2>&1 || true

# Clear stale locks from a previous container instance (otherwise the app
# exits immediately); upstream's own docker setup does the same
profile="$HOME/.local/share/MegaBasterd/MegaBasterd 2"
rm -f -- "$profile/desktop.lock" "$profile/smartproxy.sqlite3.lock" "$profile/transfer-history.sqlite3.lock" 2>/dev/null || true

# Default downloads to /output: Qt reads XDG_DOWNLOAD_DIR from
# $XDG_CONFIG_HOME/user-dirs.dirs, and the jlesage base points
# XDG_CONFIG_HOME at /config/xdg/config (not /config/.config)
xdg_config="${XDG_CONFIG_HOME:-$HOME/.config}"
mkdir -p "$xdg_config"
if [ -w /output ]; then
    echo 'XDG_DOWNLOAD_DIR="/output"' > "$xdg_config/user-dirs.dirs"
fi

cd /config
exec /opt/app/bin/megabasterd2
